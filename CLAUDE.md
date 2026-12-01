# Sketchup-connector

Cho Claude đọc (và sửa) model SketchUp đang mở, qua MCP. Sơ đồ ở `README.md`.
Quy trình làm việc (SDLC) ở `.claude/CLAUDE.md`, không ở file này.

## Commands

- `scripts\check.ps1` — **lệnh kiểm duy nhất**: lint → pytest → test trong SketchUp thật,
  ≈ 25 s, cửa sổ SketchUp bật lên rồi tự tắt. Phải đóng mọi SketchUp trước. Khoẻ mạnh:
  `no offenses detected`, `N passed`, `Success: N test, N pass, 0 fail, 0 lỗi, 0 skip`.
- `scripts\run-su-tests.ps1` — chỉ tầng SketchUp (TestUp CI), ≈ 10 s.
- `scripts\dev-install.ps1 [-Uninstall]` — nạp extension từ repo vào SketchUp 2026 (một file
  trong Plugins). **Chủ chạy**, agent không chạy.
- MCP server: `.mcp.json` (`uv run --directory mcp python server.py`), nạp khi mở phiên
  Claude Code; `eval_ruby` luôn hỏi chủ (`.claude/settings.json`).

Chi tiết từng tầng, bẫy đã gặp: `docs/testing.md`. Nghiệm thu tay: `docs/nghiem-thu.md`.

## Conventions

- **Hỗ trợ SketchUp 2026 trở lên** (2026 = Ruby 3.2). Không viết code cho bản cũ hơn,
  dù máy còn cài 2023.
- Để lên bản mới không phải viết lại: extension chỉ dùng thư viện chuẩn Ruby (`socket`,
  `json`), **không gem, không C extension**; kiểm tính năng bằng `respond_to?` thay vì so
  số phiên bản; khi kết nối, extension báo `Sketchup.version`, `RUBY_VERSION`, phiên bản
  giao thức để MCP server ẩn tool bản đó không làm được.
- Nhiều SketchUp mở cùng lúc: mỗi instance tự chọn cổng trống và ghi vào một file đăng
  ký (phiên bản, cổng, model đang mở); MCP server đọc file đó, không giả định một cổng cố định.
- Namespace Ruby: mọi thứ nằm trong `VThunh::SUConnector`. Không định nghĩa gì ở top-level
  (luật Extension Warehouse, và tránh đụng extension khác).
- **Ruby API chỉ gọi trên luồng chính.** Đọc socket bằng `UI.start_timer`, không dùng
  `Thread` để gọi `Sketchup.*` — SketchUp treo hoặc crash.
- Mọi lệnh **sửa** model bọc trong `model.start_operation` / `commit_operation` để một
  Ctrl+Z hoàn tác được trọn lệnh.
- Socket chỉ bind `127.0.0.1`.
- Tool trả dữ liệu model phải có giới hạn (lọc theo tag / selection / số lượng). Không
  đổ toàn bộ entities — model thật làm tràn context.
- Giao thức JSON giữa `mcp/` và `extension/` là **một hợp đồng**: đổi một lệnh thì sửa cả
  hai phía trong cùng commit.
- Số phiên bản một nguồn: `extension/su_connector/version.rb`. **Agent không tự tăng.**

## Architecture

- `extension/su_connector.rb` — loader, đăng ký `SketchupExtension`.
- `extension/su_connector/` — Ruby chạy trong SketchUp: socket server + các lệnh.
- `mcp/` — MCP server Python, chuyển tool call sang socket.
- `snippets/` — đoạn Ruby **chỉ đọc** cho tool `run_snippet`, chạy không hỏi quyền. Mỗi file
  mở đầu bằng khối comment (thành mô tả tool), nhận `args`. Duyệt như code: ai sửa được thư
  mục này thì chạy được Ruby trong SketchUp của chủ. `TC_Snippets` chạy mọi file.
- `milestone/` — chuỗi artifact intent → spec → plan, mỗi change một thư mục.
- `docs/` — chiến lược test, nghiệm thu trong SketchUp, phát hành, bài học.
- Build artifact (`.rbz`) ra `E:\AI\Antigravity\bin\sketchup-connector\`, không commit.

## Verifying your work

Chạy `scripts/check.ps1` và dán output trước khi báo xong. Test fail thì sửa code, không
sửa test. Chi tiết từng tầng test và bảng nghiệm thu tay trong SketchUp: `docs/`.

## Things Claude gets wrong

- (Lỗi lặp lại lần thứ hai thì ghi vào đây.)
- SDK `mcp` là 2.x: `from mcp.server.mcpserver import MCPServer, Image` — `FastMCP` /
  `mcp.server.fastmcp` của 1.x không còn.
