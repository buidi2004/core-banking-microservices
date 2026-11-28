# eKYC model asset provenance and release gate

This file records the model-weight audit performed on 2026-11-27. The application code license does not grant rights to third-party model weights. Keep a written license grant or a reviewed replacement model card next to every production model bundle.

| File | SHA-256 | Finding | Production status |
| --- | --- | --- | --- |
| `det_10g.onnx` | `5838f7fe053675b1c7a08b633df49e7af5495cee0493c7dcf6697200b85b5b91` | Exact digest matches the `det_10g.onnx` asset in yakhyo's `head-pose-estimation` release. The application uses it as SCRFD-10G. The upstream InsightFace model policy says its pretrained models are for non-commercial research; no commercial grant or complete license chain for this exact detector is present in this repository. | **HOLD** pending written rights confirmation or replacement with a detector whose weights and training-data provenance are cleared for the intended use. |
| `w600k_r50.onnx` | `4c06341c33c2ca1f86781dab0e829f88ad5b64be9fba56e56bc9ebdefc619e43` | Exact digest matches the `recognition/model.onnx` file in the public `buffalo_l` package. InsightFace identifies `buffalo_l` as SCRFD-10GF + ResNet50@WebFace600K and states its pretrained model assets are limited to non-commercial research. No commercial grant is present in this repository. | **HOLD** pending written commercial authorization or replacement with a cleared recognition model. |
| `minifasnet_v2.onnx` | `d7b3cd9ba8a7ceb13baa8c4720902e27ca3112eff52f926c08804af6b6eecc7b` | Exact digest and size match the documented MiniFASNet-V2 ONNX export. Its model card states Apache-2.0 and identifies the upstream Silent-Face-Anti-Spoofing weights. This clears the stated model license only; it does not establish production PAD performance, certification, training-data provenance, or suitability against the product's attack surface. | License appears permissive for the weights; **PAD performance and model/data risk remain unvalidated**. |

## Release gate

Do not describe the current model bundle as cleared for commercial banking deployment until Legal/Procurement records rights for the detector and recognizer weights, their redistribution inside the Docker image, and the intended evaluation/deployment use. If replacement weights are used, record source revision, model digest, license, training-data provenance, preprocessing, independent accuracy results, PAD results where applicable, and approval owner. Re-run the accuracy and latency suites after any weight replacement.

## External evaluation option

NIST FRTE 1:1 can provide an independent face-verification evaluation without the project obtaining NIST's test images: submit a stable implementation through NIST's C++ API, run its validation package, sign the participation agreement, and send an encrypted submission. Participation is free, but results are publicly attributed to the submitting organization. This is a separate organizational decision and does not evaluate DG2-specific matching, the eKYC transaction flow, or PAD.

## Sources

- InsightFace model licensing and model-pack composition: <https://github.com/deepinsight/insightface/blob/master/python-package/docs/model_zoo.md>
- `w600k_r50.onnx` matching digest: <https://huggingface.co/immich-app/buffalo_l/blob/main/recognition/model.onnx>
- `det_10g.onnx` matching digest: <https://github.com/yakhyo/head-pose-estimation/releases>
- MiniFASNet-V2 exact digest, provenance, and license: <https://huggingface.co/garciafido/minifasnet-v2-anti-spoofing-onnx/blob/main/README.md>
- NIST FRTE 1:1 participation requirements and public attribution: <https://pages.nist.gov/frvt/html/frvt11.html>
