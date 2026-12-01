# Intent: Claude tự chọn góc nhìn khi chụp model

Author: vthunh (chủ repo). Status: accepted (2026-12-02); câu hỏi mở chuyển sang spec.

## Problem

`screenshot` chỉ chụp đúng góc chủ đang để trong SketchUp. Khi Claude vẽ (C03), nó cần tự
kiểm kết quả, nhưng:

- đối tượng vừa vẽ có thể nằm ngoài khung hình, quá nhỏ, hoặc bị đồ khác che;
- nhìn phối cảnh thì khó kiểm kích thước, khe hở, căn thẳng hàng — cần nhìn bằng từ trên
  xuống hoặc chính diện;
- muốn đổi góc thì phải qua `eval_ruby` (hỏi quyền), và góc nhìn của chủ bị đổi theo, không
  tự trở lại.

Lần vẽ tủ 1200×600×800 (2026-12-02) chụp được là nhờ tủ tình cờ nằm trong khung.

## Proposed outcome

Claude gọi `screenshot` kèm (tuỳ chọn):

- **góc nhìn chuẩn**: trên, dưới, trước, sau, trái, phải, iso — các góc chính diện dùng
  phép chiếu song song (không phối cảnh) để nhìn đúng tỉ lệ;
- **zoom vào một đối tượng** (theo `persistent_id`, lấy từ `get_selection` hay kết quả vẽ)
  hoặc **zoom vừa toàn model**.

Chụp xong, **góc nhìn của chủ trở lại y như trước** (vị trí camera, phối cảnh / song song).
Không hỏi quyền: chỉ xem, không sửa model. Gọi không kèm tham số → như hôm nay.

Thành công: sau mỗi bước vẽ, Claude tự chụp được đối tượng vừa vẽ từ trên xuống và chính
diện, đủ rõ để thấy lỗi kích thước / vị trí; chủ không thấy góc nhìn của mình bị xê dịch.

## Affected users and systems

- Chủ repo, trên máy cá nhân.
- Extension: lệnh `screenshot` (thêm tham số → **đổi giao thức**, kiểu thêm tham số tuỳ chọn
  như `step` ở C03).
- MCP server: tool `screenshot`.

## Constraints

- Không sửa model: không ẩn / xoá đồ, không thêm scene, không đổi style.
- Góc nhìn của chủ phải được trả lại, kể cả khi chụp lỗi giữa chừng.
- Không để lại dấu trong lịch sử Ctrl+Z (nếu đổi camera có vào lịch sử thì phải xử lý).
- Ảnh giữ giới hạn chiều rộng hiện có (tối đa 2048).

**Ngoài phạm vi:** ẩn đồ khác để chụp riêng một đối tượng (isolate); mặt cắt (section);
đổi style / X-ray khi chụp; chụp nhiều góc trong một lần gọi; quay video.

## Open questions

1. Đổi camera bằng Ruby có vào lịch sử undo không? Trả camera về có để lại dấu không? Cần đo.
2. Đổi camera rồi `write_image` trong cùng một lần gọi: ảnh có đúng góc mới không, hay
   SketchUp cần vẽ lại màn hình trước (một nhịp timer)? Cần đo.
3. «Phía trước» theo trục nào: SketchUp quy ước Front nhìn theo +Y (trục xanh lá). Model của
   chủ có đặt mặt tiền theo quy ước đó không?
4. Zoom vào đối tượng lồng trong group / component (ví dụ cánh tủ trong tủ): `persistent_id`
   của nó tìm được nhưng toạ độ phải cộng biến đổi của các group cha. Có cần ngay bản đầu không?
5. Chủ có cần gọi được góc nhìn này bằng tay (ví dụ «cho tôi xem từ trên xuống») — tức là
   đổi góc nhìn **thật** mà không trả lại — hay chỉ Claude dùng để tự kiểm?
