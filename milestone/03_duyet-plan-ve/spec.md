# Spec: duyệt plan vẽ một lần (từ intent.md 3bb4d50)

Status: accepted (2026-12-02). Reviewed by: vthunh. Skills in force: claude-sdlc-by-anthropic.

## Requirements

1. **R1 Plan trước khi vẽ.** Trước mọi `eval_ruby` **sửa** model, Claude viết plan vẽ: các
   bước (tường bao → cửa → …), số lệnh ước tính, file bản sao sẽ lưu; rồi **dừng chờ**.
   Đây là luật trong `CLAUDE.md`, hook không ép được (hook không phân biệt đọc / sửa).
2. **R2 Mở cửa sổ duyệt.** Tin nhắn chủ gõ, bỏ khoảng trắng hai đầu, không phân biệt hoa
   thường, **đúng bằng** `ok vẽ` → mở cửa sổ duyệt (ghi file cờ: `session_id`, giờ mở, bộ
   đếm 0). Mọi tin nhắn **khác** → xoá cờ. Hệ quả: bấm Esc rồi gõ gì đó là cửa sổ đóng.
3. **R3 Trong cửa sổ.** `eval_ruby` chạy không hỏi khi cờ: cùng `session_id`, mở chưa quá
   **30 phút**, bộ đếm < **30**. Mỗi lần cho chạy, bộ đếm +1.
4. **R4 Ngoài cửa sổ.** Mọi trường hợp khác (không cờ, cờ hết hạn, đủ 30 lệnh, cờ hỏng,
   hook lỗi, Python không chạy) → `eval_ruby` **hỏi** như hôm nay, kể cả ở auto mode. Lý do
   hiện trong hộp hỏi (ví dụ «đã dùng 30/30 lệnh của lần duyệt»).
5. **R5 Bản sao trước khi vẽ.** Lệnh đầu tiên của mỗi plan: `model.save_copy` ra
   `E:\AI\Antigravity\data\sketchup-connector\ban-sao\<tên model>.<yyyymmdd-hhmm>.skp`
   (xoá được, không lên Drive). Không lưu đè file đang mở.
6. **R6 Hoàn tác theo bước.** `eval_ruby` nhận tham số tuỳ chọn `step` (chuỗi). Lệnh cùng
   `step` với lệnh Claude **ngay trước** nối vào nó (`start_operation(..., transparent = true)`)
   → một Ctrl+Z bỏ trọn bước. **Rào:** chỉ nối khi từ lệnh Claude trước tới giờ không có
   commit / undo / redo nào khác (một `ModelObserver` đếm `onTransactionCommit/Undo/Redo`);
   có thì mở operation mới. Không truyền `step` thì như hôm nay. Lệnh lỗi giữa bước:
   concern #7. **Đổi giao thức** → sửa cả `mcp/` và `extension/` cùng commit.
7. **R7 Kiểm chứng.** pytest cho logic quyết định của hook (mọi nhánh R2–R4); TestUp cho R6
   nếu làm; `scripts/check.ps1` xanh; nghiệm thu tay mục C03 trong `docs/nghiem-thu.md`.

## Design

```
chủ gõ tin nhắn ──UserPromptSubmit──> .claude/hooks/duyet_ve.py prompt
                                       "ok vẽ" → ghi cờ ; khác → xoá cờ
Claude gọi eval_ruby ──PreToolUse(matcher mcp__sketchup__eval_ruby)──> duyet_ve.py tool
                                       cờ hợp lệ → allow, đếm +1 ; còn lại → ask + lý do
```

- Một file `.claude/hooks/duyet_ve.py`, chỉ thư viện chuẩn, chạy bằng `python` hệ thống.
  Lệnh hook trong `settings.json`: `python .claude/hooks/duyet_ve.py tool || printf '<json ask>'`
  → Python lỗi / thiếu / văng exception đều rơi về «hỏi» (đã đo, xem dưới). Script chỉ in
  JSON **một lần, ở cuối**, để không có trường hợp in nửa chừng rồi văng.
- `.claude/settings.json`: **bỏ** `mcp__sketchup__eval_ruby` khỏi `ask` (luật `ask` thắng hook
  `allow`, đã đo). Thêm `hooks`. Danh sách `allow` giữ nguyên.
- File cờ: ngoài repo, `%LOCALAPPDATA%\su-connector\duyet-ve.json` (không lọt vào git). Thêm
  `deny` cho `Write`/`Edit` vào đường dẫn đó (chỉ chặn được hai tool này, xem concern #2).
- `.claude/CLAUDE.md`: bỏ câu «không có hook»; root `CLAUDE.md`: thêm luật R1 và mô tả hook.

### Đã đo (2026-12-01/02, Claude Code 2.1.325, `claude -p --model haiku`, thư mục tạm)

| Thiết lập | Chế độ | Kết quả |
|---|---|---|
| luật `ask`, không hook | default | chặn |
| luật `ask` + hook `allow` | default | **chặn** — luật thắng hook |
| hook `allow`, không luật | default | chạy |
| không luật, không hook | auto | **chạy không hỏi** |
| hook `ask`, không luật | auto, default | chặn |
| hook `allow` trên tool MCP thật (`list_sketchup`) | default | chạy (pid 60292) |
| hook `ask` trên tool MCP thật | auto | chặn |
| hook văng, mã thoát 1 | auto | **chạy không hỏi** |
| hook mã thoát 2 | auto | chặn |
| `python <script văng> \|\| printf '<ask>'` | auto | chặn |
| `python <không tồn tại> \|\| printf '<ask>'` | auto | chặn |

Mỗi dòng một lượt (hành vi, không phải thời gian). `-p` không hiện hộp hỏi, nên «chặn» là
suy ra «sẽ hỏi» ở phiên thường — nghiệm thu tay phải thấy hộp hỏi thật.

### Đã đo: operation `transparent` (2026-12-02, SketchUp 26.2.243, TestUp CI, `spike/`)

Đếm construction point; mỗi «lệnh» thêm một điểm trong một operation.

| Tình huống | Trước undo | Sau undo | Đúng ý |
|---|---|---|---|
| 3 op thường, undo 1 (đối chứng) | 3 | 2 | ✓ |
| 3 lệnh, lệnh 2–3 `transparent`, undo 1 | 3 | 0 | ✓ gộp được |
| 2 bước × 2 lệnh, undo 2 | 4 | 2 → 0 | ✓ |
| Claude A → **chủ thao tác** → Claude B `transparent`, undo 1 | 3 | 1 | ✗ B gộp vào thao tác của chủ |
| như trên **có rào** observer, undo 1 rồi 2 | 3 | 2 → 1 | ✓ không gộp |
| có rào: chủ undo giữa bước, Claude làm tiếp | — | rào không nối | ✓ |
| lệnh 1 ok → lệnh 2 `transparent` **abort** | 2 → **0** | — | ✗ abort huỷ cả lệnh 1 (concern #7) |

Mỗi tình huống một lượt (hành vi API, không phải thời gian). Tất cả trong một lần gọi Ruby;
thật thì các lệnh cách nhau nhiều nhịp timer — chưa đo, nghiệm thu tay kiểm.

## Areas of concern

| # | Điều lo ngại | Chính sách liên quan | Chủ sở hữu | Kết luận |
|---|---|---|---|---|
| 1 | Trong cửa sổ, `eval_ruby` chạy **mọi** Ruby: ghi file, gọi lệnh hệ thống, xoá đồ ngoài plan — không hộp hỏi nào | Luật cứng: sửa model phải hoàn tác được | chủ | **chấp nhận** (2026-12-02): giới hạn 30 lệnh / 30 phút / một lượt + Esc |
| 2 | Claude tự ghi file cờ qua Bash để tự mở quyền | Agent không tự duyệt | chủ | **chấp nhận phần dư** (2026-12-02): `deny` chặn Write/Edit, không chặn Bash; auto mode từng chặn hành vi kiểu này |
| 3 | Hook lỗi = chạy không hỏi (đã đo, mã thoát 1) | R4 | — | đã giải: `\|\| printf ask`, đã đo |
| 4 | Repo public: hook là code chạy trên máy chủ ở **mỗi** tin nhắn và mỗi `eval_ruby` | như `snippets/` | chủ | duyệt `.claude/hooks/` như code |
| 5 | `transparent` gộp vào **bất kỳ** op nào trước nó, kể cả thao tác tay của chủ | một Ctrl+Z hoàn tác được | — | **đã giải** bằng rào observer (R6), đã đo |
| 6 | Bản sao nằm cạnh file gốc trên `G:\My Drive` → đồng bộ lên Drive | — | chủ | **đã giải**: chủ chọn `data\…\ban-sao\` (R5) |
| 7 | Lệnh lỗi giữa bước → `abort_operation` huỷ **cả các lệnh trước của bước đó** (đã đo). Không huỷ được riêng lệnh lỗi | «lỗi giữa chừng thì model trở về như trước» (C01 R6) | chủ | **chấp nhận** (2026-12-02): lỗi trả về ghi rõ «đã hoàn tác cả bước `<step>`»; rào đảm bảo không chạm thao tác của chủ; Claude làm lại bước (trong hạn 30 lệnh) |

## Open questions carried from intent.md

1. Hoàn tác theo bước → **đã trả lời**: gộp được, cần rào (R6); còn concern #7.
2. Hook lỗi → **đã trả lời**: rơi về «hỏi» nhờ `|| printf`, đã đo.
3. Câu duyệt / giới hạn → **đã trả lời**: `ok vẽ`, 30 lệnh; đếm trong file cờ (R3). Thêm hạn 30 phút.
4. Esc có chạy hook `Stop` không → **né**: R2 xoá cờ ở tin nhắn kế tiếp + hạn 30 phút; không
   dùng hook `Stop`.
5. Bản sao lưu ở đâu → **đã trả lời**: `data\sketchup-connector\ban-sao\` (R5).
6. Repo public → concern #4.

## Out of scope

Tool vẽ chuyên dụng; skill dựng hình (repo `Sketchup-extention` / `vthunh-claude-kit`);
phân biệt `eval_ruby` đọc với sửa; hoàn tác nhiều bước một lần; dọn bản sao tự động.
