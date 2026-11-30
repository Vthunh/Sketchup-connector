# Intent: Claude đọc được model SketchUp đang mở

Author: vthunh (chủ repo). Status: accepted (2026-11-30).

## Problem

Khi làm việc với một model SketchUp, muốn hỏi Claude về nó thì hôm nay phải tự mô tả
bằng lời hoặc chụp màn hình dán vào. Claude không biết model có những gì (group,
component, tag, material, kích thước), không biết mình đang chọn cái gì, và không nhìn
được model từ góc đang xem. Mọi câu trả lời vì thế dựa vào mô tả tay, chậm và dễ sai.

## Proposed outcome

Mở SketchUp 2026 với một model bất kỳ, rồi trong Claude Code ở repo này hỏi thẳng:

- «Model đang mở có gì?» — Claude trả lời từ chính model: tên file, số group / component,
  các tag, material, đơn vị, kích thước tổng.
- «Cái tôi đang chọn là gì?» — Claude biết đúng đối tượng đang được chọn trong SketchUp.
- «Cho xem model» — Claude chụp góc nhìn hiện tại và nhìn được ảnh đó.
- Khi được yêu cầu rõ, Claude **sửa** được model (ví dụ đổi tag, đổi material), và một lần
  Ctrl+Z trong SketchUp hoàn tác trọn thao tác đó.

Thành công nghĩa là: không phải mô tả tay hay dán ảnh nữa cho các câu hỏi trên.

## Affected users and systems

- Một người dùng: chủ repo, trên máy cá nhân.
- SketchUp 2026 (cài extension của repo này).
- Claude Code (kết nối qua MCP, cấu hình trong repo).

## Constraints

- SketchUp 2026 trở lên; không hỗ trợ bản cũ hơn.
- Chỉ chạy trong máy: kết nối giữa Claude và SketchUp chỉ ở `127.0.0.1`, không ra mạng.
- **Không mất dữ liệu**: Claude không tự lưu đè file `.skp`; mọi thay đổi trên model phải
  hoàn tác được bằng một Ctrl+Z.
- Model thật có thể rất lớn: Claude chỉ nhận bản tóm tắt hoặc phần được lọc, không đổ
  toàn bộ model.
- Mở nhiều SketchUp cùng lúc không được làm hỏng kết nối.
- Extension không dùng gem hay thư viện biên dịch, để lên SketchUp bản mới không phải
  viết lại.
- Kiểm chứng: test chạy tự động được (`docs/testing.md`) + nghiệm thu tay trong SketchUp.

**Ngoài phạm vi:** đọc file `.skp` khi SketchUp đóng; SketchUp bản cũ; đưa lên Extension
Warehouse hay ký extension; LayOut.

## Open questions

1. Bản đầu có cho Claude **sửa** model không, hay chỉ đọc trước rồi thêm quyền sửa ở change
   sau? Nếu có sửa: mỗi lần sửa có phải chủ bấm đồng ý không?
2. Sửa bằng một lệnh «chạy Ruby tuỳ ý» (mạnh, làm được mọi thứ, nhưng khó kiểm soát) hay
   bằng vài lệnh sửa cụ thể có giới hạn?
3. Những câu hỏi nào chủ sẽ hỏi nhiều nhất trong công việc thật (đếm component, diện tích,
   khối lượng, kiểm tag/material, ...)? Danh sách này quyết định tool chỉ-đọc nào làm trước.
4. Model thật lớn cỡ nào (số entity, dung lượng file)? Quyết định ngưỡng tóm tắt.
5. Ngoài Claude Code, có cần dùng từ Claude Desktop không?
