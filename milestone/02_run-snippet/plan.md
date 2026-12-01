# Plan: C02 `run_snippet` — đoạn Ruby lưu sẵn trong repo, chạy không phải hỏi (2026-12-01)

Change **nhỏ** (chỉ `plan.md`): thêm một tool chỉ đọc, **không đổi giao thức JSON** — phía
Python gửi lệnh `eval_ruby` đã có. Ý lấy từ «saved snippets» của Cloudflare Code Mode.

**Vấn đề.** Câu hỏi lặp lại về model hiện phải qua `eval_ruby`, chủ bấm đồng ý mỗi lần.
Viết tool riêng cho từng câu tốn sửa cả Ruby lẫn Python và đổi giao thức.

**Cách làm.** Đoạn Ruby trả lời câu đó lưu thành `snippets/<ten>.rb` trong repo. Chủ duyệt
nó **một lần** lúc merge, sau đó Claude gọi `run_snippet(name, args)` mà không bị hỏi.
Thêm một câu hỏi mới = thêm một file `.rb`, không sửa code.

## Quy ước một snippet

- Tên file: `[a-z0-9][a-z0-9-]*\.rb`, nằm thẳng trong `snippets/` (không thư mục con).
- Mở đầu bằng khối comment `#`: dòng đầu là mô tả một câu, các dòng sau mô tả `args`.
  Khối này là phần Claude đọc được trong mô tả tool.
- Nhận tham số qua biến `args` (Hash khoá chuỗi, có thể rỗng). Giá trị cuối là kết quả.
- **Chỉ đọc model.** Không sửa entity, không `model.save`, không mở hộp thoại, không ghi
  file. Code không kiểm được điều này; người kiểm là chủ lúc duyệt diff (xem Risks).
- Có giới hạn đầu ra (`args["limit"]`, mặc định 50) như các tool đọc khác.

## Files that change

- `mcp/server.py` — tool `run_snippet(name: str, args: dict | None = None, pid: int | None = None)`;
  hàm `snippet_code(name, args) -> str`; mô tả tool sinh lúc khởi động từ khối comment
  đầu mỗi snippet (gán `__doc__` trước `@mcp.tool()`).
- `snippets/dem-theo-tag.rb` (mới) — snippet đầu tiên: đếm Group/ComponentInstance trên
  toàn model (kể cả lồng trong component, qua `model.definitions` → `instances`) theo tag,
  trả `{ total_tags:, items: [[tag, so_luong], ...] }` sắp giảm dần, cắt ở `limit`.
- `mcp/tests/test_su_client.py` — test cho `snippet_code` và `run_snippet` (xem Proof).
- `tests/su/TC_Snippets.rb` (mới) — chạy **mọi** file trong `snippets/` trong SketchUp thật.
- `.claude/settings.json` — thêm `mcp__sketchup__run_snippet` vào `allow`.
- `CLAUDE.md` — Architecture thêm dòng `snippets/`; Conventions thêm «snippet chỉ đọc, duyệt
  như code».
- `docs/nghiem-thu.md` — mục C02.
- `milestone/ROADMAP.md` — dòng trạng thái.

**Không đổi:** `extension/` (giao thức, lệnh `eval_ruby` giữ nguyên), `su_client.py`.

## Order of work

1. **Test fail trước** (`test_su_client.py`), xác nhận fail vì `snippet_code` chưa có:
   - tên hợp lệ ra code `args = JSON.parse("<base64>".unpack1("m")); ` + nội dung file,
     **không xuống dòng** giữa tiền tố và nội dung (giữ số dòng trong backtrace khớp file);
   - `args=None` → `{}`; args có `"`, `'`, `\`, `#{}`, xuống dòng, tiếng Việt → phần nằm
     giữa hai dấu `"` chỉ gồm ký tự base64 `[A-Za-z0-9+/=]`, giải mã ra đúng JSON ban đầu;
   - tên `../x`, `a/b`, `A`, `x.rb`, chuỗi rỗng, tên không có file → `ToolError`, thông báo
     liệt kê các snippet hiện có;
   - `run_snippet` với `FakeSketchUp`: gửi đúng **một** lệnh `eval_ruby` với code ở trên;
   - mô tả tool `run_snippet` có tên và dòng mô tả của từng snippet.
2. `snippet_code` + `run_snippet` trong `server.py` → pytest xanh.
   JSON sinh bằng `json.dumps(args, ensure_ascii=True)` rồi base64: chuỗi Ruby không thể bị
   phá bằng dấu nháy, và JSON thuần ASCII nên không vướng encoding ASCII-8BIT khi `unpack1`.
3. `snippets/dem-theo-tag.rb`.
4. `TC_Snippets.rb`: dựng model nhỏ (2 tag, group + component lồng nhau như `TC_Commands`),
   với mỗi file trong `snippets/` ghép đúng tiền tố như bước 1 với `args = {}`, chạy qua
   `Commands.eval_ruby`, khẳng định không lỗi. Riêng `dem-theo-tag`: khẳng định số đếm đúng
   trên model dựng sẵn, và `limit: 1` chỉ trả 1 mục.
5. `settings.json`, `CLAUDE.md`, `docs/nghiem-thu.md`.
6. `scripts/check.ps1` xanh, dán output. Chủ nạp lại phiên Claude Code để MCP server đọc
   snippet mới, nghiệm thu tay mục C02.

Commit: `test(C02)` (bước 1), `feat(C02)` (2–5), `docs(C02)` (nghiệm thu).

## Risks

- **Snippet chạy không hỏi = bất kỳ ai sửa được `snippets/` chạy được Ruby trong SketchUp
  của chủ.** Repo đang **public**: người ngoài chỉ gửi được PR, không ghi thẳng vào `main`;
  nhưng một nhánh checkout có snippet lạ thì MCP server nạp nó ngay. Lớp bảo vệ: chủ duyệt
  mọi file `snippets/*.rb` như code, và chỉ chạy Claude Code trên nhánh đã duyệt.
- **«Chỉ đọc» không được code ép.** Snippet vẫn chạy qua `eval_ruby` nên vẫn trong một
  operation (Ctrl+Z hoàn tác được), nhưng không bị chặn sửa model, ghi file hay `model.save`.
  - *Đã cân nhắc, loại:* thêm tham số `rollback: true` cho lệnh `eval_ruby` để Ruby luôn
    `abort_operation` → ép được «không đổi model» (không ép được ghi file / mạng). Loại vì
    đổi giao thức → thành change lớn (intent/spec). Làm sau nếu chủ muốn.
  - *Đã cân nhắc, loại:* quét nội dung snippet tìm `save`, `erase!`, `=`… — dễ lách, cho cảm
    giác an toàn giả.
- **Mô tả tool chỉ cập nhật khi MCP server khởi động lại** (mở phiên Claude Code mới). Snippet
  mới thêm giữa phiên thì `run_snippet` vẫn chạy được (đọc file mỗi lần gọi) nhưng Claude
  không biết nó có. Chấp nhận.
- **`args` là biến cục bộ trên `TOPLEVEL_BINDING`**, còn sống sang lần `eval_ruby` sau. Vô
  hại: mỗi lần chạy snippet gán lại, và `eval_ruby` tự viết không dùng `args`.
- **`MCPServer` 2.x có đọc `__doc__` gán động không** — chưa kiểm. Không đọc thì dùng tham số
  mô tả của decorator nếu có; ghi lệch vào plan.
- **`dem-theo-tag` trên model lớn**: duyệt mọi instance của mọi definition (model mục 10 có
  479 definition). Đo thời gian ở nghiệm thu; chậm quá 2 s thì ghi lại, chưa tối ưu trước.
- Snippet không qua rubocop (`SourcePath: extension`). Chấp nhận: TC_Snippets chạy thật từng
  file, bắt lỗi cú pháp và API sai.

## Proof

- `scripts/check.ps1` xanh: `no offenses detected`; pytest tăng các test ở bước 1;
  SketchUp `Success`, `TC_Snippets` có trong kết quả, 0 fail / 0 lỗi / 0 skip.
- Nghiệm thu tay (`docs/nghiem-thu.md`, mục C02), trên model thật:
  1. Hỏi «model có bao nhiêu đồ theo từng tag?» → Claude gọi `run_snippet("dem-theo-tag")`,
     **không** hiện hộp hỏi quyền; số liệu khớp với cách chủ tự kiểm (Tags panel / Outliner
     lọc theo tag) trên 2 tag chọn ngẫu nhiên.
  2. `run_snippet("../x")` hoặc tên không có → lỗi nêu danh sách snippet, SketchUp không chạy gì.
  3. Đo thời gian `dem-theo-tag` trên model lớn của mục 10 (3 lượt, bỏ lượt đầu, trung vị kèm
     biên độ).

## Quyết định chờ chủ

1. Cho `run_snippet` vào `allow` (không hỏi) — đây là lý do làm C02. Không đồng ý thì đặt
   `ask` và C02 gần như không còn giá trị.
2. Snippet đầu tiên là `dem-theo-tag`, hay bạn có câu hỏi thật hay gặp hơn để làm snippet đầu?
