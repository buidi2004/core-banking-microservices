# -*- coding: utf-8 -*-
"""Hình 2.6 — Sơ đồ quan hệ thực thể tầng tri thức pgvector của chatbot-service (:5438)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, save, NAVY, GREEN, GRAY

W, H = 18.0, 9.8
fig, ax = new_fig(W, H)

zone(ax, 0.35, 0.45, 17.3, 8.95, "TẦNG TRI THỨC POSTGRESQL + PGVECTOR (:5438 · ewallet_chatbot_db)", GREEN)

box(ax, 0.80, 5.65, 4.9, 2.85,
    ("rag_documents",
     "PK: id (UUID)",
     "source_file · title · category",
     "content_hash (SHA-256) · updated_at"), "data")

box(ax, 6.80, 5.45, 5.4, 3.05,
    ("rag_chunks",
     "PK: id (UUID) · FK: document_id",
     "chunk_index · content (TEXT)",
     "embedding VECTOR(384) (HNSW)",
     "tsv TSVECTOR (BM25 Full-Text)"), "data")

box(ax, 13.10, 5.65, 4.1, 2.85,
    ("semantic_cache",
     "PK: id (UUID)",
     "query_vec VECTOR(384)",
     "answer · sources · ttl_expires"), "proc")

box(ax, 3.40, 1.15, 5.2, 2.75,
    ("chat_sessions",
     "PK: session_id (UUID)",
     "user_id · active_topic · state",
     "created_at · last_active_at"), "proc")

box(ax, 9.80, 1.15, 5.6, 2.75,
    ("chat_messages",
     "PK: id (UUID) · FK: session_id",
     "role (user/assistant) · content",
     "layer_used · latency_ms · grounded"), "proc")

arrow(ax, 5.70, 7.05, 6.80, 7.05, "1 : N", color=GREEN, off=(0.0, 0.28))
arrow(ax, 12.20, 7.05, 13.10, 7.05, "Cache hit", color=NAVY, ls=(0, (4, 3)), off=(0.0, 0.28))
arrow(ax, 8.60, 2.52, 9.80, 2.52, "1 : N", color=NAVY, off=(0.0, 0.28))
arrow(ax, 12.60, 3.90, 9.50, 5.45, "Citations", color=GRAY, ls=(0, (4, 3)), off=(0.65, 0.0))

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_6_pgvector_erd"))
