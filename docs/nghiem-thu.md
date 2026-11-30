# Nghiệm thu tay trong SketchUp

Thứ test tự động không chạm tới: đường đầu-cuối Claude Code → MCP → SketchUp thật, trên model
thật. Mỗi change chạm Ruby API thêm một mục. Mục chưa làm ghi «chưa có bằng chứng», không
để trống.

## C01 — kết nối tối thiểu (SketchUp 2026)

Chuẩn bị: `scripts\dev-install.ps1` đã chạy; mở Claude Code **mới** trong repo (để nạp
`.mcp.json`), duyệt server `sketchup` khi được hỏi; mở SketchUp 2026 với một model thật.

| # | Yêu cầu | Làm gì | Đạt khi | Kết quả |
|---|---|---|---|---|
| 1 | R2 | hỏi «có SketchUp nào đang mở?» | `list_sketchup` ra đúng pid, phiên bản 26.x, tên model | chưa có bằng chứng |
| 2 | R1, R3 | «model đang mở có gì?» | tên file, đơn vị, kích thước, số group/component, tag, material khớp với Outliner / Tags / Materials | chưa có bằng chứng |
| 3 | R4 | chọn 1 group rồi hỏi «tôi đang chọn gì?» | đúng tên, tag, material, kích thước như Entity Info | chưa có bằng chứng |
| 4 | R5 | «cho xem model» | Claude mô tả đúng ảnh góc nhìn hiện tại | chưa có bằng chứng |
| 5 | R6 | nhờ Claude đổi tag một group bằng `eval_ruby` | Claude Code **hỏi trước** khi chạy; sau đó một Ctrl+Z trả về như cũ | chưa có bằng chứng |
| 6 | R6 | nhờ Claude chạy đoạn Ruby lỗi | báo lỗi, model không đổi | chưa có bằng chứng |
| 7 | R2 | mở thêm SketchUp thứ hai, hỏi lại câu 2 | Claude báo nhiều instance, hỏi chọn pid | chưa có bằng chứng |
| 8 | R8 | dùng SketchUp bình thường 5 phút khi extension chạy | không giật, không lỗi trong Ruby Console | chưa có bằng chứng |
| 9 | R7 | lần đầu mở SketchUp sau dev-install | không có hộp hỏi Windows Firewall (bind 127.0.0.1) | chưa có bằng chứng |
| 10 | intent Q4 | câu 2 trên model lớn nhất của chủ | ghi số entity / thời gian trả lời / có bị cắt `limit` không | chưa có bằng chứng |
