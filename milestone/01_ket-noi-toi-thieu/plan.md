# Plan: C01 Claude đọc được model SketchUp đang mở (from intent.md dda6187 / spec.md c86a65d)

Status: accepted (2026-11-30). Requirement R1–R10 là của `spec.md`.

## Files that change

Lint (R10):
- `Gemfile` (mới) — `gem "rubocop-sketchup", "~> 2.2"`; `Gemfile.lock` (mới, sinh bởi bundler).
- `.rubocop.yml` (mới) — `plugins: [rubocop-sketchup]`, `TargetRubyVersion: 3.2`,
  `SketchUp: { SourcePath: extension, TargetSketchUpVersion: 2026 }`. Lint chạy với
  `--only SketchupRequirements,SketchupDeprecations,SketchupBugs extension`.
- `.gitignore` — thêm `vendor/` (gem cài vào `vendor/bundle` của repo, không đụng gem chung).

Extension Ruby (R1, R2, R3–R8):
- `extension/su_connector.rb` (mới) — loader: `SketchupExtension.new("SU Connector",
  File.join(__dir__, "su_connector", "main"))`, `Sketchup.register_extension(ext, true)`.
- `extension/su_connector/version.rb` — thêm `PROTOCOL_VERSION = 1`.
- `extension/su_connector/main.rb` (mới) — require các file dưới, gọi `Server.start` một
  lần (`unless file_loaded?(__FILE__)`).
- `extension/su_connector/commands.rb` (mới) — `Commands.call(name, args) → Hash`, mỗi lệnh
  một hàm, **không biết gì về socket**:
  - `hello` → `{protocol, sketchup: Sketchup.version, ruby: RUBY_VERSION, extension: VERSION, commands: [...]}`
  - `get_model_info(limit=50)` → `{title, path, saved: !model.modified?, units, bounds
    (Sketchup.format_length), counts (top-level theo typename), definitions,
    tags/materials/scenes: {total, items[0...limit]}}`
  - `get_selection(limit=50)` → `{total, items: [{type, persistent_id, name, definition, tag,
    material, size: [w,h,d] format_length, children}]}`
  - `screenshot(width=1024, trần 2048)` → `view.write_image(filename:, width:, height: tỉ lệ
    theo view)` vào thư mục tạm → `{path}`
  - `eval_ruby(code)` → `start_operation("Claude: eval_ruby", true)`; `eval(code,
    TOPLEVEL_BINDING)`; `commit_operation`; trả `{result: inspect cắt 20 000 ký tự}`. Lỗi →
    `abort_operation`, ném `CommandError(RUBY_ERROR, message + 10 dòng backtrace)`.
  - Lệnh lạ → `CommandError(UNKNOWN_CMD)`.
- `extension/su_connector/server.rb` (mới) — `TCPServer.new("127.0.0.1", 0)`,
  `UI.start_timer(0.1, true)`: `accept_nonblock`, `read_nonblock` mỗi client, cắt theo `\n`,
  kiểm `token` (sai → `BAD_TOKEN`), JSON hỏng → `BAD_JSON`, gọi `Commands`, ghi một dòng
  JSON trả lời. Cờ `@busy` chặn timer chạy lồng. Mọi exception bắt trong khối timer.
- `extension/su_connector/registry.rb` (mới) — ghi
  `%LOCALAPPDATA%\su-connector\instances\<pid>.json` `{pid, port, token, protocol,
  sketchup_version, model_title, model_path}` (token `SecureRandom.hex(32)`); xoá ở
  `AppObserver#onQuit`; cập nhật title/path ở `onNewModel` / `onOpenModel` và
  `ModelObserver#onSaveModel`.

MCP server Python (R1, R2, R5):
- `mcp/pyproject.toml` (mới) — Python ≥ 3.10, deps `mcp`; dev `pytest`.
- `mcp/su_client.py` (mới) — `list_instances(registry_dir)` (đọc file, `hello` từng cái,
  kết nối thất bại → xoá file), `call(instance, cmd, args, timeout=30)` (mỗi lần gọi một
  kết nối: `hello` → kiểm `protocol == 1` → lệnh), `pick(instances, pid)`.
- `mcp/server.py` (mới) — FastMCP; tool `list_sketchup`, `get_model_info`, `get_selection`,
  `screenshot` (đọc PNG → `Image`, xoá file), `eval_ruby` (mô tả tool ghi: không tự gọi
  `start_operation`, không `model.save`). Bốn tool sau nhận `pid` tuỳ chọn.
- `mcp/tests/test_su_client.py` (mới) — socket server giả trong thread.

Cấu hình, script, docs (R6, R9):
- `.mcp.json` (mới) — `sketchup`: `uv run --directory mcp python server.py`.
- `.claude/settings.json` (mới) — `permissions.ask: ["mcp__sketchup__eval_ruby"]`.
- `scripts/dev-install.ps1` (mới) — ghi `%APPDATA%\SketchUp\SketchUp <Version>\SketchUp\Plugins\su_connector_dev.rb`
  (`$LOAD_PATH` + `require` về `extension/` của repo); `-Uninstall` xoá đúng file đó; in
  đường dẫn. **Chủ chạy.**
- `scripts/check.ps1` (mới) — lint → pytest → `run-su-tests.ps1`; dừng ở bước đỏ đầu tiên;
  tìm Ruby qua PATH, không có thì `C:\Ruby3*-x64\bin`.
- `tests/su/TC_Commands.rb` (mới) — `setup` dựng 2 group, 1 component 2 instance, 2 tag,
  1 material trên `empty.skp`; kiểm từng lệnh, `limit`, cắt kết quả, selection rỗng / có,
  `eval_ruby` lỗi thì model không đổi (đếm entity trước / sau), thành công thì một
  `Sketchup.undo` trả về như cũ.
- `tests/su/TC_Protocol.rb` (mới) — socket thật tới server trong cùng SketchUp: token
  đúng / sai, lệnh lạ, JSON hỏng, file registry tồn tại và đúng cổng. Không chờ được trả lời
  đồng bộ (server chạy trên timer cùng luồng) → test gọi thẳng hàm xử lý một dòng của
  server với chuỗi JSON, và chỉ kiểm `TCPServer` đang nghe đúng cổng ghi trong registry.
- `tests/su/TC_Smoke.rb` — thêm kiểm `defined?(VThunh::SUConnector)`, báo «chưa chạy
  dev-install.ps1» nếu thiếu.
- `docs/testing.md` — tầng 1 (lint), tầng 2 (pytest), tầng 3; `check.ps1`.
- `docs/nghiem-thu.md` (mới) — bảng nghiệm thu tay R1–R8.
- `CLAUDE.md` — Commands: `check.ps1`, `dev-install.ps1`; `README.md` nếu cấu trúc đổi.
- `milestone/ROADMAP.md`.

## Order of work

1. Lint: `Gemfile`, `.rubocop.yml`, `bundle config set --local path vendor/bundle`,
   `bundle install`. Chạy lint (sẽ đỏ `FileStructure` cho tới khi có loader — đúng mong đợi).
2. `commands.rb` + `TC_Commands.rb` (viết test trước, xác nhận đỏ vì thiếu lệnh).
3. Loader, `main.rb`, `server.rb`, `registry.rb`, `TC_Protocol.rb`. Lint xanh.
4. `dev-install.ps1` → **chủ chạy** → `run-su-tests.ps1` xanh.
5. `su_client.py` + pytest; `server.py`.
6. `check.ps1` xanh cả ba tầng; dán output.
7. `.mcp.json`, `.claude/settings.json`. **Chủ khởi động lại Claude Code** để nạp MCP
   server và duyệt server `sketchup` của project.
8. Nghiệm thu tay theo `docs/nghiem-thu.md` trên **một model thật của chủ** (đo kích thước
   trả về để chỉnh `limit` — intent Q4).
9. Docs, CLAUDE.md, ROADMAP; commit theo từng bước (`feat(C01)`, `test(C01)`, `docs(C01)`).

## Risks

- **Bước 7 cần khởi động lại Claude Code**: server MCP trong `.mcp.json` chỉ nạp khi mở
  phiên. Phiên đang chạy (gồm cuộc trao đổi này) phải mở lại; mọi thứ cần nhớ đã ở trong
  repo. Chưa kiểm extension VS Code có nạp lại MCP mà không cần mở phiên mới không.
- **Timer chạy lồng**: `UI.start_timer` có thể gọi lại khối khi khối trước còn chạy (ví dụ
  `eval_ruby` mở hộp thoại). Chặn bằng `@busy`.
- **File registry mồ côi** khi SketchUp crash (không có `onQuit`): Python xoá file khi kết
  nối thất bại.
- **Instance của test**: SketchUp do `run-su-tests.ps1` mở cũng nạp extension, mở server và
  ghi registry trong ~10 s. Vô hại (file tự xoá khi thoát); MCP có thể thấy nó nếu gọi đúng
  lúc đó.
- **Tường lửa Windows** có thể hỏi khi SketchUp mở cổng — bind `127.0.0.1` thường không bị
  hỏi, chưa kiểm.
- **Lần chạy `uv` đầu** tải package `mcp` qua mạng.
- API FastMCP trả ảnh (`Image`) và `view.write_image(hash)` trên 2026: kiểm ngay khi viết,
  lệch thì ghi vào plan.
- `dev-install.ps1` và một bản `.rbz` cài thật cùng lúc → nạp extension hai lần. Ngoài phạm
  vi (chưa phát hành); `-Uninstall` gỡ bản dev.
- Phương án đã loại: kiểm pid còn sống bằng API Windows (thêm `psutil` hoặc `ctypes`) — thử
  kết nối là bằng chứng thật hơn và không thêm phụ thuộc; test đầu-cuối Python ↔ SketchUp
  tự động (spec concern #7).

## Proof

- `scripts\check.ps1` xanh, dán output: lint `no offenses`, pytest toàn bộ pass,
  `Success: N test, N pass, 0 fail, 0 lỗi, 0 skip`.
- Test chứng minh: `eval_ruby` lỗi → số entity không đổi; thành công → một `Sketchup.undo`
  trả về như cũ (R6); token sai → `BAD_TOKEN` (R7); `limit` cắt danh sách nhưng `total` đúng
  (R3, R4); pytest: nhiều instance không truyền `pid` → lỗi kèm danh sách, file registry chết
  bị xoá, lệch `protocol` → lỗi rõ (R1, R2).
- `docs/nghiem-thu.md` điền đủ R1–R8 trên SketchUp 2026 với model thật của chủ; mục nào
  không làm được ghi «chưa có bằng chứng».

## Lệch plan khi implement (ghi theo luật 7)

1. **SDK `mcp` là 2.3.0**: `FastMCP` / `mcp.server.fastmcp` đã đổi thành
   `MCPServer` / `mcp.server.mcpserver` (API `@tool()`, `Image(data=, format=)` giữ nguyên).
   Ghim `mcp>=2.3,<3`. `uv` tự chọn Python 3.14 do nó quản lý.
2. **TestUp bỏ qua im lặng file test nạp lỗi** (gặp khi viết `TC_Commands` trước
   `commands.rb`: kết quả vẫn `Success`, 2 test). `run-su-tests.ps1` đối chiếu mọi `TC_*.rb`
   với class trong kết quả, thiếu thì thoát 7.
3. `.claude/settings.json` thêm `allow` cho 4 tool chỉ đọc (plan chỉ ghi `ask` cho
   `eval_ruby`), để đọc model không hỏi mỗi lần.
4. Số phiên bản lặp ở loader `su_connector.rb` (loader không được nạp file khác theo quy
   ước SketchUp); `TC_Protocol#test_loader_version_matches_version_rb` bắt lệch.
5. `list_instances`: chỉ xoá file registry khi **cổng từ chối kết nối**; quá thời gian thì
   giữ file, báo `BUSY` (SketchUp đang chạy lệnh dài không bị coi là đã chết).
6. Kiểm đột biến R6: bỏ `abort_operation` → `test_eval_ruby_error_leaves_model_unchanged` đỏ
   (Expected 4, Actual 5); đã trả lại.
7. **Lỗi bị SDK che** (nghiệm thu tay mục 6): mcp 2.x chỉ chuyển nguyên văn `ToolError`,
   exception khác thành «Error executing tool <tên>». `SketchUpError` đổi sang kế thừa
   `ToolError`; pytest `test_tool_error_text_reaches_claude` gọi qua `server.mcp.call_tool`.
