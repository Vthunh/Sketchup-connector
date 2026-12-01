# ROADMAP

Bảng tổng mọi change. **Append-only**: không sửa dòng cũ, đổi trạng thái thì thêm dòng
mới. Lệch với git thì git đúng.

Giai đoạn: 1-Plan · 2-Design · 3-Build · 4-Test · nghiệm thu · xong · huỷ

| # | Change | Giai đoạn | Ngày | Ghi chú |
|---|---|---|---|---|
| 00 | spike-testup-ci | 1-Plan | 2026-11-30 | đo TestUp 2 chế độ CI trên SketchUp 2026: headless, focus cửa sổ, Welcome/license, KeepOpen; kết quả vào `docs/testing.md` |
| 01 | ket-noi-toi-thieu | 1-Plan | 2026-11-30 | 4 tool (`get_model_info`, `get_selection`, `screenshot`, `eval_ruby`) + `scripts/check.ps1` + `.mcp.json`; chờ C00 |
| 00 | spike-testup-ci | 3-Build | 2026-11-30 | plan được chấp nhận |
| 00 | spike-testup-ci | 4-Test | 2026-11-30 | tầng 3 chạy được: mở kèm file mẫu (Welcome chặn khi mở trống), ≈ 10 s/lượt, chỉ tin JSON; chờ chủ xác nhận lượt focus |
| 00 | spike-testup-ci | xong | 2026-11-30 | focus cửa sổ không cần (chủ xác nhận lượt 5); kết quả ở `docs/testing.md` |
| 01 | ket-noi-toi-thieu | 2-Design | 2026-11-30 | intent được chấp nhận, 5 câu hỏi mở chuyển sang spec |
| 01 | ket-noi-toi-thieu | 3-Build | 2026-11-30 | spec được chấp nhận (thêm R10 lint) |
| 01 | ket-noi-toi-thieu | nghiệm thu | 2026-11-30 | check.ps1 xanh (lint 0, pytest 9, SketchUp 21); chờ mở phiên Claude Code mới + nghiệm thu tay |
| 01 | ket-noi-toi-thieu | nghiệm thu | 2026-12-01 | nghiệm thu tay 10/10 đạt (`docs/nghiem-thu.md`); lỗi mục 6 sửa ở e128de6; chờ chủ duyệt diff |
| 01 | ket-noi-toi-thieu | xong | 2026-12-01 | chủ **tạm duyệt** diff (fa95bc5..29e2cf2), chưa đọc từng dòng; câu hỏi mở Q3 (câu hỏi hay gặp) chờ dùng thật |
| 02 | run-snippet | 1-Plan | 2026-12-01 | change nhỏ: tool `run_snippet` chạy `snippets/*.rb` (chủ duyệt lúc merge) không hỏi; qua lệnh `eval_ruby` sẵn có, không đổi giao thức; chờ chủ chấp nhận plan |
| 02 | run-snippet | nghiệm thu | 2026-12-01 | check.ps1 xanh (lint 0, pytest 21, SketchUp 24); chờ mở phiên Claude Code mới + nghiệm thu tay C02 |
| 02 | run-snippet | nghiệm thu | 2026-12-01 | nghiệm thu tay 3/3 đạt (`docs/nghiem-thu.md`): không hỏi quyền, `BEP`/`Light` khớp, ≈ 330 ms trên model mục 10 C01; chờ chủ duyệt diff |
| 03 | duyet-plan-ve | 2-Design | 2026-12-01 | change lớn: duyệt plan vẽ một lần (`ok vẽ`), `eval_ruby` không hỏi trong lượt đó, tối đa 30 lệnh; intent được chấp nhận; đã đo hook vs luật `ask`; chưa đo Ctrl+Z theo bước |
| 03 | duyet-plan-ve | 3-Build | 2026-12-02 | spec được chấp nhận: hook `ok vẽ` (đã đo hook vs `ask`, hook lỗi → hỏi), `step` + rào observer (đã đo TestUp), bản sao ra `data\`; chờ plan |
| 03 | duyet-plan-ve | 3-Build | 2026-12-02 | plan được chấp nhận: giữ PROTOCOL_VERSION 1, hạn 30 phút |
| 03 | duyet-plan-ve | nghiệm thu | 2026-12-02 | check.ps1 xanh (lint 0, pytest 46, SketchUp 32); đo hook thật qua `claude -p` auto mode: tin thường chặn, `ok vẽ` cho chạy; chờ phiên Claude Code mới + nghiệm thu tay C03 |
| 04 | doc-cai-dat-scene-phim-tat | 1-Plan | 2026-12-02 | change nhỏ: 3 snippet chỉ đọc (`doc-cai-dat`, `doc-scene`, `doc-phim-tat`), không đổi giao thức; sửa đi qua `eval_ruby` + `ok vẽ`; chờ chủ chấp nhận plan |
| 04 | doc-cai-dat-scene-phim-tat | nghiệm thu | 2026-12-02 | plan được chấp nhận; check.ps1 xanh (lint 0, pytest 46, SketchUp 35); `get_shortcuts` đúng định dạng phím\tlệnh trên 2026; chờ phiên Claude Code mới + nghiệm thu tay C04 |
| 05 | screenshot-goc-nhin | 2-Design | 2026-12-02 | change lớn: `screenshot` thêm góc nhìn chuẩn + zoom vào đối tượng, trả lại góc nhìn của chủ; intent được chấp nhận, 5 câu hỏi mở chuyển sang spec |
| 05 | screenshot-goc-nhin | 3-Build | 2026-12-02 | spec được chấp nhận: 7 góc, zoom id / đường dẫn (lồng tự tính khung, mơ hồ → AMBIGUOUS), trả lại camera; đã đo camera không vào undo, view.camera sống, view.zoom sai với đồ lồng; giữ PROTOCOL_VERSION 1 |
| 05 | screenshot-goc-nhin | 3-Build | 2026-12-02 | plan viết xong, chờ chủ chấp nhận |
| 05 | screenshot-goc-nhin | nghiệm thu | 2026-12-02 | plan được chấp nhận; check.ps1 xanh (lint 0, pytest 47, SketchUp 41); 3 test đo sai lúc đầu (mặt trắng trùng nền, fixture che) — sửa cách đo, ghi trong plan; chờ phiên Claude Code mới + nghiệm thu tay C05 |
