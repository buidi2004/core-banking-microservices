"""Lightweight ONNX Runtime embedding model drop-in for SentenceTransformer.

Avoids loading multi-GB PyTorch/CUDA/Triton runtime libraries when running
``intfloat/multilingual-e5-small`` for RAG query/passage embedding.
"""
from __future__ import annotations

import logging
import os
from typing import Iterable, Union

import numpy as np
import onnxruntime as ort
from huggingface_hub import hf_hub_download
from tokenizers import Tokenizer

logger = logging.getLogger("onnx_embedder")


class OnnxEmbeddingModel:
    """Drop-in replacement for SentenceTransformer.encode() backed by ONNX Runtime."""

    def __init__(self, model_name: str = "intfloat/multilingual-e5-small", max_length: int = 512) -> None:
        self.model_name = model_name
        self.max_length = max_length
        self.device = "cpu"

        preferred_onnx = os.getenv("EMBED_ONNX_FILE", "onnx/model_qint8_avx512_vnni.onnx").strip()
        onnx_candidates = [preferred_onnx, "onnx/model.onnx", "model.onnx"]
        model_path = self._download_first(model_name, onnx_candidates)
        tok_path = self._download_first(model_name, ["onnx/tokenizer.json", "tokenizer.json"])

        self._tokenizer = Tokenizer.from_file(tok_path)
        self._tokenizer.enable_truncation(max_length=max_length)
        pad_id = self._tokenizer.token_to_id("<pad>")
        if pad_id is None:
            pad_id = 0
        pad_tok = "<pad>" if self._tokenizer.token_to_id("<pad>") is not None else "[PAD]"
        self._tokenizer.enable_padding(pad_id=pad_id, pad_token=pad_tok)

        sess_opts = ort.SessionOptions()
        sess_opts.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_BASIC
        sess_opts.intra_op_num_threads = max(1, int(os.getenv("EMBED_THREADS", "2")))
        sess_opts.inter_op_num_threads = 1
        sess_opts.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
        sess_opts.enable_mem_pattern = False
        # Keep idle memory low after batch ingestion completes.
        sess_opts.enable_cpu_mem_arena = False

        self._session = ort.InferenceSession(
            model_path,
            sess_options=sess_opts,
            providers=["CPUExecutionProvider"],
        )
        self._input_names = {inp.name for inp in self._session.get_inputs()}
        self._output_name = self._session.get_outputs()[0].name
        self._dim = self._infer_dim()
        logger.info("Loaded ONNX embedding model %s (%s, dim=%d, threads=%d)", model_name, os.path.basename(model_path), self._dim, sess_opts.intra_op_num_threads)

    @staticmethod
    def _download_first(repo_id: str, candidates: list[str]) -> str:
        # Check local cache first to avoid network HEAD latency on every restart.
        for local_only in (True, False):
            last_err: Exception | None = None
            for filename in candidates:
                try:
                    return hf_hub_download(repo_id=repo_id, filename=filename, local_files_only=local_only)
                except Exception as exc:
                    last_err = exc
        raise RuntimeError(f"Could not locate {candidates} in {repo_id}: {last_err}")

    def _infer_dim(self) -> int:
        out_shape = self._session.get_outputs()[0].shape
        if out_shape and isinstance(out_shape[-1], int) and out_shape[-1] > 0:
            return int(out_shape[-1])
        return 384

    def _encode_batch(self, batch_texts: list[str], normalize_embeddings: bool) -> np.ndarray:
        encodings = self._tokenizer.encode_batch(batch_texts)
        input_ids = np.array([enc.ids for enc in encodings], dtype=np.int64)
        attention_mask = np.array([enc.attention_mask for enc in encodings], dtype=np.int64)

        feeds: dict[str, np.ndarray] = {
            "input_ids": input_ids,
            "attention_mask": attention_mask,
        }
        if "token_type_ids" in self._input_names:
            feeds["token_type_ids"] = np.zeros_like(input_ids, dtype=np.int64)

        last_hidden = self._session.run([self._output_name], feeds)[0]
        mask_expanded = np.expand_dims(attention_mask.astype(np.float32), axis=-1)
        summed = np.sum(last_hidden * mask_expanded, axis=1)
        counts = np.clip(np.sum(mask_expanded, axis=1), a_min=1e-9, a_max=None)
        pooled = (summed / counts).astype(np.float32)

        if normalize_embeddings:
            norms = np.clip(np.linalg.norm(pooled, axis=1, keepdims=True), a_min=1e-12, a_max=None)
            pooled = pooled / norms
        return pooled

    def encode(
        self,
        sentences: Union[str, Iterable[str]],
        normalize_embeddings: bool = True,
        batch_size: int = 32,
        **_kwargs,
    ) -> np.ndarray:
        single = isinstance(sentences, str)
        texts = [sentences] if single else list(sentences)
        if not texts:
            return np.empty((0, self._dim), dtype=np.float32)

        step = max(1, int(batch_size or 32))
        chunks = [
            self._encode_batch(texts[i : i + step], normalize_embeddings=normalize_embeddings)
            for i in range(0, len(texts), step)
        ]
        result = np.vstack(chunks) if len(chunks) > 1 else chunks[0]
        return result[0] if single else result
