# -*- coding: utf-8 -*-
"""Hình 2.17 — Quy trình AI-DLC, TDD trước khi code & Kim tự tháp kiểm thử 4 tầng đa ngôn ngữ."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from style_common import new_fig, box, zone, arrow, ortho_arrow, save, NAVY, GREEN, CRIMSON, GRAY
from matplotlib.patches import Polygon

W, H = 18.0, 12.6
fig, ax = new_fig(W, H)

# ---- CỘT TRÁI: QUY TRÌNH AI-DLC & TDD TRƯỚC KHI CODE
zone(ax, 0.35, 0.40, 8.35, 11.80, "CHU TRÌNH AI-DLC & TDD TRƯỚC KHI CODE", NAVY)

steps = [
    ("1. Truy vết ngữ cảnh (Graphify & MCP)",
     "graphify query / affected (0 token) · codebase-memory", "data"),
    ("2. Contract-First & Schema-First",
     "contracts/ (Protobuf buf · OpenAPI · JSON Schema) · Flyway", "proc"),
    ("3. TDD: RED -> GREEN -> REFACTOR",
     "Viết test trước từ golden/testdata · Cấm skip/hard-code", "err"),
    ("4. Cổng chất lượng đa ngôn ngữ (Quality Gate)",
     "precommit-polyglot.sh · ci.yml (Java · Go · Rust · .NET 9)", "proc"),
    ("5. Đồng bộ tri thức & Phát hành",
     "graphify update . · Skill archify/taste · Docker & APK CI", "data"),
]

y = 10.15
ys_left = []
for title, sub, kind in steps:
    box(ax, 0.65, y, 7.75, 1.45, (title, sub), kind)
    ys_left.append(y)
    y -= 2.28

for i in range(len(steps) - 1):
    arrow(ax, 4.525, ys_left[i], 4.525, ys_left[i + 1] + 1.45, "", color=NAVY)

# Vòng lặp phản hồi từ Bước 4 lên Bước 3 nếu test fail
ortho_arrow(ax, [(8.40, ys_left[3] + 0.72), (8.60, ys_left[3] + 0.72),
                 (8.60, ys_left[2] + 0.72), (8.40, ys_left[2] + 0.72)],
            "Fail", color=CRIMSON, ls=(0, (4, 3)), label_pos=(8.55, (ys_left[2] + ys_left[3]) / 2.0 + 0.72))

# ---- CỘT PHẢI: KIM TỰ THÁP KIỂM THỬ 4 TẦNG ĐA NGÔN NGỮ
zone(ax, 9.10, 0.40, 8.55, 11.80, "KIM TỰ THÁP KIỂM THỬ 4 TẦNG (POLYGLOT)", GREEN)

# Vẽ khung tam giác mờ phía sau làm hình tượng kim tự tháp
tri = Polygon([(13.375, 11.55), (9.45, 0.85), (17.30, 0.85)],
              closed=True, facecolor="#F5F8FA", edgecolor=GRAY,
              linestyle=(0, (4, 3)), linewidth=1.0, zorder=1)
ax.add_patch(tri)

# 4 tầng từ đỉnh xuống đáy (rộng dần theo hình kim tự tháp)
box(ax, 10.90, 9.55, 4.95, 1.55,
    ("T4: E2E & AI Eval", "scripts/e2e/01–35 (34 kịch bản)", "153 golden · Benchmark eKYC"), "err", zorder=4)

box(ax, 10.10, 6.95, 6.55, 1.75,
    ("T3: Integration & Testcontainers",
     "Java *IntegrationTest · Go miniredis",
     ".NET Testcontainers + Respawn · FastAPI"), "proc", zorder=4)

box(ax, 9.80, 4.25, 7.15, 1.85,
    ("T2: Contract, Snapshot & Fuzz",
     "buf lint/breaking · validate_contracts.py · Mobile guard",
     "Verify.Xunit snapshot · FsCheck property · Go fuzz"), "data", zorder=4)

box(ax, 9.35, 1.15, 8.05, 2.25,
    ("T1 (Đáy): Unit Test & Static Gate (10 Ngôn ngữ)",
     "Java mvn | Go -race | .NET 9 xUnit | Rust cargo test",
     "Python pytest | Ruby rspec | Elixir mix | Kotlin gradle",
     "Node/PHP | Flutter (72+12 tệp) | React Vitest (6 tệp)"), "proc", zorder=4)

# Mũi tên leo tầng kiểm chứng từ đáy lên đỉnh
arrow(ax, 13.375, 3.40, 13.375, 4.25, "", color=GREEN, zorder=5)
arrow(ax, 13.375, 6.10, 13.375, 6.95, "", color=GREEN, zorder=5)
arrow(ax, 13.375, 8.70, 13.375, 9.55, "", color=GREEN, zorder=5)

# Liên kết từ Quality Gate (Bước 4) sang Tháp kiểm thử
arrow(ax, 8.40, ys_left[3] + 0.72, 9.35, 2.27, "Chạy toàn bộ", color=NAVY, off=(0.0, 0.35), zorder=5)

save(fig, os.path.join(os.path.dirname(os.path.abspath(__file__)), "hinh_2_17_aidlc_tdd_pyramid"))
