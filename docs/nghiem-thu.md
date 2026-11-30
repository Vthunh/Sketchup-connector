# Nghiệm thu tay trong SketchUp

Thứ test tự động không chạm tới: đường đầu-cuối Claude Code → MCP → SketchUp thật, trên model
thật. Mỗi change chạm Ruby API thêm một mục. Mục chưa làm ghi «chưa có bằng chứng», không
để trống.

## C01 — kết nối tối thiểu (SketchUp 2026)

Chuẩn bị: `scripts\dev-install.ps1` đã chạy; mở Claude Code **mới** trong repo (để nạp
`.mcp.json`), duyệt server `sketchup` khi được hỏi; mở SketchUp 2026 với một model thật.

| # | Yêu cầu | Làm gì | Đạt khi | Kết quả |
|---|---|---|---|---|
| 1 | R2 | hỏi «có SketchUp nào đang mở?» | `list_sketchup` ra đúng pid, phiên bản 26.x, tên model | **đạt** (2026-11-30): pid 40028, 26.2.243, `2026-10-18_HP4`; chủ khớp Task Manager |
| 2 | R1, R3 | «model đang mở có gì?» | tên file, đơn vị, kích thước, số group/component, tag, material khớp với Outliner / Tags / Materials | **đạt**: mm, ~13348×9923×3300, 1 Group gốc, component 104 (cắt 50), tag 24, material 24, scene 8; chủ khớp Outliner/Tags/Materials |
| 3 | R4 | chọn 1 group rồi hỏi «tôi đang chọn gì?» | đúng tên, tag, material, kích thước như Entity Info | **đạt** (chọn ComponentInstance thay group): `PFMAX.DWG#6`, tag `Layer0` (UI hiện «Untagged», chủ chấp nhận), material `null` (UI «Default»), ~700×90×850 mm |
| 4 | R5 | «cho xem model» | Claude mô tả đúng ảnh góc nhìn hiện tại | **đạt**: Claude tả mặt cắt phối cảnh khách–tắm–ngủ, chủ xác nhận khớp |
| 5 | R6 | nhờ Claude đổi tag một group bằng `eval_ruby` | Claude Code **hỏi trước** khi chạy; sau đó một Ctrl+Z trả về như cũ | **đạt** (2026-11-30): Claude Code hỏi trước; group gốc (pid 37234148) `Layer0`→`Fur`, chủ bấm Ctrl+Z một lần, đọc lại `Layer0`. Chỉ một thay đổi nên chưa chứng minh nhiều thay đổi gộp một undo |
| 6 | R6 | nhờ Claude chạy đoạn Ruby lỗi | báo lỗi, model không đổi | **không đạt** (2026-11-30): model không đổi (đổi tag rồi `raise` → đọc lại vẫn `Layer0`), nhưng Claude chỉ nhận «Error executing tool eval_ruby», mất nội dung lỗi Ruby. Nguyên nhân: `SketchUpError` kế thừa `Exception`, SDK mcp 2.x che mọi exception không phải `ToolError` |
| 7 | R2 | mở thêm SketchUp thứ hai, hỏi lại câu 2 | Claude báo nhiều instance, hỏi chọn pid | chưa có bằng chứng |
| 8 | R8 | dùng SketchUp bình thường 5 phút khi extension chạy | không giật, không lỗi trong Ruby Console | chưa có bằng chứng |
| 9 | R7 | lần đầu mở SketchUp sau dev-install | không có hộp hỏi Windows Firewall (bind 127.0.0.1) | **đạt** (2026-11-30): chủ không thấy hộp hỏi; pid 40028 chỉ Listen `127.0.0.1:64354` (`Get-NetTCPConnection`); không có firewall rule nào cho `SketchUp.exe` (hộp hỏi từng hiện thì Windows đã tạo rule) |
| 10 | intent Q4 | câu 2 trên model lớn nhất của chủ | ghi số entity / thời gian trả lời / có bị cắt `limit` không | chưa có bằng chứng |
