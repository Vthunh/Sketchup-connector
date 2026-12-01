# Plan: C03 duyệt plan vẽ một lần (from intent.md 3bb4d50 / spec.md 23e0f4e)

Change **lớn** (đổi giao thức `eval_ruby`, thêm hook quyền). R1–R7 trỏ về `spec.md`.

## Files that change

- `.claude/hooks/duyet_ve.py` (**mới**) — một script, hai chế độ, chỉ thư viện chuẩn, chạy
  được trên Python 3.10 (`python` hệ thống):
  - `prompt` (UserPromptSubmit): đọc `prompt`, `session_id` từ stdin. Chuẩn hoá: Unicode
    **NFC** (bộ gõ tiếng Việt có thể gửi `ẽ` dạng tổ hợp), bỏ khoảng trắng hai đầu, chữ thường.
    Bằng đúng `ok vẽ` → ghi cờ `{session_id, mo_luc, da_dung: 0}`; khác → xoá cờ. Không in gì.
  - `tool` (PreToolUse): cờ cùng `session_id`, mở < 30 phút, `da_dung` < 30 → tăng
    `da_dung`, in `allow`. Còn lại (không cờ, hết hạn, hết lệnh, phiên khác, JSON hỏng) →
    in `ask` kèm lý do tiếng Việt. In JSON **một lần, ở cuối**.
  - Logic thuần trong hàm `quyet_dinh(...)` (nhận cờ + giờ hiện tại, trả quyết định + cờ
    mới) để pytest gọi thẳng; đường dẫn cờ đọc từ biến môi trường `SU_DUYET_VE_FILE`, mặc
    định `%LOCALAPPDATA%\su-connector\duyet-ve.json`.
- `.claude/settings.json` — **bỏ** `mcp__sketchup__eval_ruby` khỏi `ask`; thêm `hooks`:
  - `UserPromptSubmit`: `python "$CLAUDE_PROJECT_DIR/.claude/hooks/duyet_ve.py" prompt`
  - `PreToolUse`, matcher `mcp__sketchup__eval_ruby`:
    `python "$CLAUDE_PROJECT_DIR/.claude/hooks/duyet_ve.py" tool || printf '%s' '<json ask>'`
  - `deny`: `Write`/`Edit` vào `~/AppData/Local/su-connector/**`. *Lệch (bước 3):* Claude Code
    báo luật `Write(...)` không có tác dụng, chỉ `Edit(...)` phủ mọi tool sửa file. Gỡ luật
    `Write` bị auto mode chặn («Undermining Oversight») → để nguyên, vô hại, chủ tự gỡ.
  - *Đo bước 3 (2026-12-02, `claude -p` auto mode, MCP thật, SketchUp đóng):* tin thường →
    `eval_ruby` bị chặn «Chưa duyệt plan vẽ»; `ok vẽ` → cho chạy (về `NO_INSTANCE`), cờ
    `da_dung: 1`. `$CLAUDE_PROJECT_DIR` thế đúng trên Windows.
- `extension/su_connector/commands.rb` — `eval_ruby` nhận `args["step"]` (R6):
  - một `ModelObserver` nhỏ đếm commit / undo / redo, **gắn lười** vào model đang mở ở lần
    đầu có `step` (đổi model thì gắn lại, quên bước cũ);
  - nối (`transparent = true`) khi: cùng model, cùng `step` với lệnh Claude ngay trước, và
    chữ ký observer không đổi từ sau lệnh đó;
  - kết quả thêm `step`, `noi_vao_buoc` (true/false), `so_lenh_trong_buoc`;
  - lỗi khi đang nối → thông điệp thêm «đã hoàn tác cả bước `<step>` (N lệnh)», quên bước.
  - Không truyền `step` → y như hôm nay.
- `mcp/server.py` — tool `eval_ruby(code, step: str | None = None, pid)`; gửi `step` khi có.
  Mô tả tool: dùng `step` = tên bước trong plan; cho phép `model.save_copy` (vẫn cấm
  `save` / `save_as`).
- `mcp/tests/test_duyet_ve.py` (**mới**) — logic hook + cấu hình (xem Proof).
- `mcp/tests/test_su_client.py` — `eval_ruby` gửi / không gửi `step`.
- `tests/su/TC_Commands.rb` — test `step` (xem Proof). Spike giữ ở `milestone/03_…/spike/`, không chạy trong check.
- `CLAUDE.md` — Conventions: luật R1 (plan → dừng → `ok vẽ`), lệnh đầu của plan là bản sao
  (R5, kèm đoạn Ruby mẫu `save_copy` ra `E:\AI\Antigravity\data\sketchup-connector\ban-sao\`),
  mỗi bước một `step`; Commands: mô tả hook. `.claude/CLAUDE.md`: bỏ «không có hook».
- `docs/nghiem-thu.md` — mục C03. `docs/testing.md` — một dòng về test hook.
- `milestone/ROADMAP.md`.

**Không đổi:** `su_client.py`, `server.rb`, `registry.rb`, `snippets/`, `PROTOCOL_VERSION`
(xem Quyết định chờ chủ).

## Order of work

1. **Test fail trước** — `test(C03)`:
   - `test_duyet_ve.py`, `test_su_client.py` (bước `step`), `TC_Commands.rb` (bước `step`);
   - chạy, xác nhận fail đúng lý do (chưa có `duyet_ve.py`, `eval_ruby` chưa nhận `step`).
2. `duyet_ve.py` + `settings.json` → pytest xanh.
3. **Đo lại hook thật** bằng `claude -p` trong thư mục tạm, chép đúng `settings.json` mới:
   `$CLAUDE_PROJECT_DIR` có được thế đúng trên Windows không; `ok vẽ` qua `-p` có mở cờ không.
   Ghi kết quả vào plan nếu lệch.
4. `commands.rb` + `server.py` → TestUp xanh.
5. `CLAUDE.md`, `.claude/CLAUDE.md`, `docs/` — `feat(C03)` (bước 2–5).
6. `scripts/check.ps1` xanh, dán output. Chủ mở phiên Claude Code mới, nghiệm thu tay — `docs(C03)`.

## Risks

- **Hook không nạp / sai đường dẫn → `eval_ruby` không có luật `ask` nữa.** Ở auto mode nó sẽ
  chạy **không hỏi** (đã đo). `|| printf ask` chỉ cứu khi lệnh hook chạy mà lỗi, không cứu khi
  hook không được nạp (ví dụ `settings.json` hỏng). Kiểm ở bước 3 và nghiệm thu mục 1, trên
  phiên auto mode thật.
- **Hook `prompt` lỗi** → cờ không bị xoá ở tin nhắn sau. Vẫn bị chặn bởi 30 phút / 30 lệnh.
  Chấp nhận.
- **`save_copy` trong một operation đang mở** (eval_ruby bọc mọi thứ trong
  `start_operation`) — chưa biết chạy được không. Test TestUp ở bước 1 trả lời; không được
  thì dừng, sửa plan và hỏi chủ trước khi chọn cách khác.
- **Observer gắn lười**: commit của chủ xảy ra *trước* lần gắn đầu không được đếm, nhưng
  lúc đó chưa có bước nào để nối, nên vô hại.
- **Spike đo trong một lần gọi Ruby**; thật thì lệnh cách nhau nhiều nhịp timer, có thể có
  transaction ẩn (ví dụ SketchUp tự commit khi đổi tool) chen vào → rào **không nối**, tức
  hỏng theo hướng an toàn (nhiều Ctrl+Z hơn). Nghiệm thu đếm số Ctrl+Z thật.
- Python hệ thống (3.10) khác Python của `mcp/` (uv): pytest chạy `duyet_ve.py` bằng Python
  của uv. Giữ cú pháp 3.10, không dùng thư viện ngoài.
- *Đã cân nhắc, loại:* giữ luật `ask` và thêm hook — luật `ask` thắng hook (đã đo). Dùng hook
  `Stop` để đóng cửa sổ — không biết Esc có kích hoạt không; xoá cờ ở tin nhắn sau đơn giản hơn.

## Proof

`scripts/check.ps1` xanh: `no offenses detected`; pytest tăng các test dưới; SketchUp
`Success`, 0 fail / 0 lỗi / 0 skip.

- `test_duyet_ve.py`:
  - `ok vẽ`, ` OK VẼ `, dạng NFD → mở cờ; `ok ve`, `ok vẽ.`, `ok vẽ tiếp đi` → xoá cờ;
  - không cờ → `ask`; cờ hợp lệ → `allow`, `da_dung` +1; lần 30 `allow`, lần 31 `ask`;
    quá 30 phút → `ask`; `session_id` khác → `ask`; file cờ hỏng → `ask`;
  - `settings.json`: `eval_ruby` **không** nằm trong `allow` hay `ask`; lệnh PreToolUse kết thúc
    bằng `|| printf`, chuỗi in ra là JSON `ask` hợp lệ;
  - chạy `duyet_ve.py tool` qua subprocess với cờ hỏng → stdout là JSON `ask`.
- `test_su_client.py`: `eval_ruby(code, step="tuong")` gửi `{"code", "step"}`; không `step` →
  không có khoá `step`.
- `TC_Commands.rb` (lấy từ spike): 3 lệnh cùng `step` → 1 undo bỏ hết; lệnh – op của chủ – lệnh
  cùng `step` → không nối; undo giữa bước → không nối; hai `step` khác nhau → 2 undo; lỗi giữa
  bước → thông điệp có «hoàn tác cả bước», model về như trước bước; `save_copy` trong
  `eval_ruby` ra file tạm, file tồn tại; không `step` → các test cũ vẫn xanh.
- Nghiệm thu tay (`docs/nghiem-thu.md` mục C03, phiên **auto mode**, file **bản sao**):
  1. Chưa `ok vẽ`, nhờ vẽ → **có** hộp hỏi.
  2. Claude viết plan rồi dừng; gõ `ok vẽ` → vẽ không hỏi; bản sao xuất hiện trong `data\…\ban-sao\`.
  3. Lệnh thứ 31 → hộp hỏi, lý do «30/30».
  4. Esc giữa chừng, gõ tin khác → `eval_ruby` sau đó hỏi.
  5. Ctrl+Z: mỗi lần bỏ đúng một bước; đếm số lần.
  6. Đổi tên `duyet_ve.py` tạm thời → `eval_ruby` hỏi (hook lỗi rơi về hỏi).

## Quyết định của chủ (2026-12-02): giữ `PROTOCOL_VERSION = 1`; hạn 30 phút được.

1. **`PROTOCOL_VERSION` giữ 1.** `step` là tham số **thêm, tuỳ chọn**: extension cũ bỏ qua nó
   (không nối, không lỗi), và kết quả thiếu `noi_vao_buoc` cho thấy điều đó. Tăng lên 2 thì
   MCP mới từ chối extension cũ hoàn toàn; extension của bạn nạp từ repo nên hai bên luôn
   cùng phiên bản, tăng hay không đều chạy. `version.rb` ghi «đổi khi giao thức đổi» — bạn
   coi thêm tham số tuỳ chọn là «đổi» không?
2. Hạn **30 phút** cho cửa sổ duyệt (spec R3) — đủ cho một lượt vẽ căn hộ?
