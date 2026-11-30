# Spec: Claude đọc được model SketchUp đang mở (từ intent.md dda6187)

Status: accepted (2026-11-30). Reviewed by: vthunh. Skills in force: claude-sdlc-by-anthropic.

## Requirements

1. **R1 Bắt tay.** Khi kết nối, extension trả: phiên bản giao thức, `Sketchup.version`,
   `RUBY_VERSION`, phiên bản extension, danh sách lệnh nó hỗ trợ. MCP server từ chối làm
   việc (báo lỗi rõ ràng) nếu phiên bản giao thức khác với nó.
2. **R2 Nhiều instance.** Mỗi SketchUp đang mở có extension tự đăng ký (cổng, phiên bản,
   model đang mở). Claude liệt kê được các instance; một instance thì dùng luôn, nhiều thì
   tool nhận tham số chọn instance. Instance đã tắt không được làm hỏng kết nối.
3. **R3 `get_model_info`** — tên / đường dẫn file, đã lưu chưa, đơn vị, bounding box tổng,
   số entity theo loại (face, edge, group, component instance), số definition, danh sách
   tag, material, scene. Mỗi danh sách cắt ở `limit` (mặc định 50) kèm tổng thật.
4. **R4 `get_selection`** — các entity đang chọn, tối đa `limit` (mặc định 50): loại,
   `persistent_id`, tên, tên definition, tag, material, kích thước bounding box (theo đơn
   vị của model), số con nếu là group / component. Kèm tổng số đang chọn.
5. **R5 `screenshot`** — chụp view hiện tại (`view.write_image`), trả **ảnh** để Claude
   nhìn được; tham số `width` (mặc định 1024, trần 2048).
6. **R6 `eval_ruby`** — chạy đoạn Ruby trong SketchUp, trả `inspect` của kết quả (cắt ở
   20 000 ký tự) hoặc lỗi kèm backtrace. Mọi thay đổi gói trong **một** operation để một
   Ctrl+Z hoàn tác trọn; lỗi giữa chừng thì `abort_operation` (model trở về như trước).
   Mỗi lần gọi Claude Code **hỏi chủ** (quyền `ask`, xem Design).
7. **R7 Chỉ trong máy.** Socket chỉ bind `127.0.0.1`; mỗi request phải mang token của
   instance (xem Design) — tiến trình khác trên máy không đoán được.
8. **R8 Không treo SketchUp.** Socket xử lý trên luồng chính bằng `UI.start_timer`, không
   dùng `Thread` gọi API SketchUp. SketchUp vẫn dùng bình thường khi không có request.
9. **R9 Kiểm chứng.** `scripts/check.ps1` một lệnh chạy hết test, thoát khác 0 khi fail;
   bảng nghiệm thu tay `docs/nghiem-thu.md` cho R1–R8 trong SketchUp 2026.
10. **R10 Lint.** `rubocop-sketchup` (các nhóm `SketchupRequirements`, `SketchupDeprecations`,
   `SketchupBugs`, `TargetSketchUpVersion` = 2026, `TargetRubyVersion` = 3.2) chạy **đầu
   tiên** trong `check.ps1`, không cần mở SketchUp. Ruby 3.4.13 (RubyInstaller, `C:\Ruby34-x64`)
   chủ đã cài — rubocop chỉ đọc mã nên Ruby chạy nó không cần trùng 3.2 của SketchUp;
   gem ghim phiên bản bằng `Gemfile` + `Gemfile.lock` trong repo (`bundle install`).

## Design

```
Claude Code ──stdio/MCP──> mcp/server.py ──TCP 127.0.0.1:<cổng>, JSON từng dòng──> extension (trong SketchUp)
                               │                                                         │
                               └──── đọc %LOCALAPPDATA%\su-connector\instances\*.json ◄──┘ ghi khi khởi động
```

**Extension (Ruby, `extension/`):**
- `su_connector.rb` — loader `SketchupExtension`, nạp khi SketchUp khởi động.
- `su_connector/server.rb` — `TCPServer.new("127.0.0.1", 0)` (hệ điều hành chọn cổng
  trống), `accept_nonblock` + đọc không chặn trong `UI.start_timer(0.1, true)`.
- `su_connector/registry.rb` — ghi `instances\<pid>.json` = `{pid, port, token,
  sketchup_version, model_title, model_path, protocol}`; token 32 byte ngẫu nhiên
  (`SecureRandom`); xoá file ở `AppObserver#onQuit`; cập nhật `model_title/path` khi mở /
  lưu model khác.
- `su_connector/commands.rb` — mỗi lệnh một hàm `(model, args) → Hash`, **tách khỏi
  socket** để test gọi thẳng được.
- `su_connector/version.rb` — đã có.

**Giao thức** (phiên bản 1), mỗi message một dòng JSON:
```
→ {"id": 1, "token": "...", "cmd": "get_selection", "args": {"limit": 50}}
← {"id": 1, "ok": true, "result": {...}}
← {"id": 1, "ok": false, "error": {"code": "BAD_TOKEN" | "UNKNOWN_CMD" | "RUBY_ERROR" | ..., "message": "..."}}
```
Lệnh đầu tiên của mỗi kết nối là `hello` (R1).

**MCP server (Python, `mcp/`):** `uv` + package `mcp` (FastMCP), Python ≥ 3.10.
- Tool: `list_sketchup` (R2), `get_model_info`, `get_selection`, `screenshot`, `eval_ruby`;
  bốn tool sau nhận `pid` tuỳ chọn.
- Chọn instance: đọc thư mục `instances\`, bỏ (và xoá) file có pid không còn sống. Không
  có instance nào → lỗi «Chưa mở SketchUp hoặc extension chưa nạp». Nhiều instance mà không
  truyền `pid` → lỗi kèm danh sách để Claude hỏi lại.
- `screenshot`: extension ghi PNG vào thư mục tạm, trả đường dẫn; server đọc file, trả
  `Image` cho Claude, xoá file.
- Timeout mỗi request 30 s.

**Cấu hình Claude Code (trong repo):**
- `.mcp.json` — server `sketchup`: `uv run --directory mcp server.py`.
- `.claude/settings.json` — `permissions.ask: ["mcp__sketchup__eval_ruby"]`: đây là **cổng
  tất định** cho mọi thay đổi model (lớp hook/permission, không phụ thuộc Claude nhớ luật).

**Nạp extension khi phát triển:** `scripts/dev-install.ps1` ghi một file loader nhỏ vào
`%APPDATA%\SketchUp\SketchUp 2026\SketchUp\Plugins\` trỏ về `extension/` của repo (sửa
code → khởi động lại SketchUp là có). **Chủ chạy** script này một lần.

**Test** (`docs/testing.md` cập nhật):
- Tầng 1 + 3 gộp: không có Ruby ngoài SketchUp trên máy, nên test lệnh Ruby chạy bằng
  TestUp trong SketchUp (~10 s, C00). `tests/su/TC_Commands.rb` gọi thẳng `commands.rb`
  trên file mẫu; `TC_Protocol.rb` mở socket tới chính server trong SketchUp (token đúng /
  sai, lệnh lạ, JSON hỏng).
- Tầng 2: `mcp/tests/` pytest với socket server giả (chọn instance, pid chết, lệch giao
  thức, timeout, ảnh).
- `scripts/check.ps1` = pytest rồi `run-su-tests.ps1`.
- Nội dung để test (vài group, component, tag, material) do test tự dựng trong `setup`
  trên `empty.skp`, không thêm file `.skp` mới: tái tạo được, đọc được trong diff.

## Areas of concern

| # | Điều lo ngại | Chính sách liên quan | Chủ sở hữu | Kết luận |
|---|---|---|---|---|
| 1 | **`eval_ruby` có trong bản đầu không** (intent Q1, Q2). Đề xuất: **có**, vì chưa biết câu hỏi thật nào hay gặp (Q3) — `eval_ruby` trả lời được mọi câu, còn tool riêng chỉ làm sau khi biết câu nào lặp lại. Phương án khác: bản đầu chỉ đọc, `eval_ruby` để C02. | intent: «không mất dữ liệu» | chủ | **chủ đồng ý 2026-11-30**: có `eval_ruby` trong bản đầu, quyền `ask` |
| 2 | **`eval_ruby` không chặn được việc lưu file bằng kỹ thuật**: Ruby tuỳ ý gọi được `model.save`. Lớp bảo vệ thật là quyền `ask` (chủ đọc đoạn code trước khi cho chạy) + Ctrl+Z. Không có cách chặn tuyệt đối mà vẫn giữ Ruby tuỳ ý. | intent: «Claude không tự lưu đè .skp» | chủ | **chủ chấp nhận 2026-11-30**: lớp bảo vệ là quyền `ask` + Ctrl+Z |
| 3 | `eval_ruby` dài chạy trên luồng chính → **SketchUp đứng hình** tới khi xong; timeout 30 s chỉ ở phía Python, không dừng được Ruby đang chạy. | R8 | chủ | **chủ chấp nhận 2026-11-30** |
| 4 | Đoạn Ruby tự gọi `start_operation` lồng trong operation của connector → Ctrl+Z có thể không trọn. Ghi vào mô tả tool để Claude không làm vậy. | R6 | kỹ thuật | ghi vào mô tả tool |
| 5 | `scripts/dev-install.ps1` ghi vào thư mục Plugins của SketchUp — nằm ngoài repo, đụng môi trường của chủ. Đề xuất: chủ tự chạy, script chỉ ghi đúng một file và in ra đường dẫn để gỡ. | `.claude/CLAUDE.md` luật 6 | chủ | **chủ đồng ý 2026-11-30**: chủ tự chạy, script ghi một file và in đường dẫn gỡ |
| 6 | Token nằm trong file ở `%LOCALAPPDATA%` của user: chống được tiến trình của user khác, **không** chống được phần mềm độc hại chạy dưới chính user đó (nó đọc được file). Mức này đủ cho máy cá nhân? | R7 | chủ | **chủ chấp nhận 2026-11-30**: đủ cho máy cá nhân |
| 8 | Chưa kiểm `rubocop-sketchup` bản mới nhất có nhận `TargetSketchUpVersion: 2026` không (tài liệu liệt kê tới 2018, forum có người dùng 2025). Không nhận thì đặt giá trị cao nhất nó nhận và ghi lại. | R10 | kỹ thuật | **giải quyết 2026-11-30**: thử trong thư mục gem tạm — `rubocop-sketchup` 2.2.0 (rubocop 1.93.0) trên Ruby 3.4.13 nhận `TargetSketchUpVersion: 2026` (bảng phiên bản của gem có tới 2026.2), bắt đúng `GlobalMethods`; `SourcePath` phải là `extension/` (một file `.rb` gốc có `SketchupExtension.new`) |
| 7 | Test giao thức đầu-cuối Python ↔ SketchUp thật **không tự động** trong bản này (TestUp tắt SketchUp sau khi chạy, pytest không bám được). Đường đầu-cuối kiểm bằng nghiệm thu tay. | R9 | kỹ thuật | chấp nhận, ghi «chưa có bằng chứng tự động» |

## Open questions carried from intent.md

1. Sửa model trong bản đầu? → **chuyển cho chủ**, Areas of concern #1.
2. Ruby tuỳ ý hay lệnh sửa cụ thể? → đề xuất Ruby tuỳ ý + quyền `ask` (#1, #2); lệnh sửa cụ
   thể làm sau khi biết thao tác nào lặp lại.
3. Câu hỏi thật hay gặp nhất? → **chưa trả lời**. Bản này làm tool đọc chung (R3, R4, R5) +
   `eval_ruby`; sau một thời gian dùng, câu nào lặp lại thì thành tool riêng (change sau).
4. Model thật lớn cỡ nào? → **chưa trả lời**. Mặc định `limit` 50, cắt text 20 000 ký tự;
   nghiệm thu tay đo trên một model thật của chủ để chỉnh.
5. Claude Desktop? → ngoài phạm vi; MCP là chuẩn chung nên thêm cấu hình sau được.

## Out of scope

- Đọc `.skp` khi SketchUp đóng (C SDK).
- Tool sửa model chuyên biệt (đổi tag, material, ...) — chỉ có `eval_ruby`.
- Đóng gói `.rbz` phát hành và lệnh build (làm khi chủ muốn phát hành lần đầu).
- Claude Desktop, LayOut, SketchUp < 2026, Extension Warehouse, ký extension.
