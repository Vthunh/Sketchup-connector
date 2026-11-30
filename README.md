# Sketchup-connector

Cho Claude đọc (và sửa) model SketchUp đang mở, qua MCP.

```
Claude Code ──MCP/stdio──> mcp/ (Python) ──JSON/TCP 127.0.0.1──> extension/ (Ruby, chạy trong SketchUp 2026)
```

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| `extension/su_connector.rb` | File loader, đăng ký `SketchupExtension` |
| `extension/su_connector/` | Mã Ruby: socket server và các lệnh |
| `mcp/` | MCP server Python, chuyển tool call sang socket |
| `.mcp.json` | Cấu hình để Claude Code trong repo này tự kết nối |
| `milestone/` | Chuỗi intent → spec → plan, mỗi change một thư mục; quy trình ở `.claude/CLAUDE.md` |
| `docs/` | Chiến lược test, cấu hình TestUp, bảng nghiệm thu trong SketchUp, bài học. `CLAUDE.md` chỉ ghi lệnh kiểm (`scripts/check.ps1`) và trỏ sang đây |

Hai phần chung một giao thức JSON, nên để chung repo: đổi một lệnh thì sửa cả hai
bên trong cùng một commit.

## Build

Chỉ nhắm SketchUp 2026. File `.rbz` build ra `E:\AI\Antigravity\bin\`, không commit.
