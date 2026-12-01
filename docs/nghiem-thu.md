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
| 6 | R6 | nhờ Claude chạy đoạn Ruby lỗi | báo lỗi, model không đổi | **đạt** (2026-11-30, sau e128de6): pid 14972, đổi tag group gốc (pid 37234148) sang `Fur` rồi `raise ArgumentError` → Claude nhận `RUBY_ERROR: ArgumentError: <thông điệp>` kèm backtrace; đọc lại vẫn `Layer0`. Lần đầu **không đạt**: chỉ nhận «Error executing tool eval_ruby» vì `SketchUpError` không kế thừa `ToolError` |
| 7 | R2 | mở thêm SketchUp thứ hai, hỏi lại câu 2 | Claude báo nhiều instance, hỏi chọn pid | **đạt** (2026-11-30): `get_model_info` không pid → `MANY_INSTANCES` liệt kê pid 14972 (`2026-10-18_HP4`) và pid 37100 (chưa đặt tên); gọi lại với `pid=37100` ra đúng model mẫu (đơn vị in, 1 component `Sree`, 21 material) |
| 8 | R8 | dùng SketchUp bình thường 5 phút khi extension chạy | không giật, không lỗi trong Ruby Console | **đạt** (2026-12-01): chủ dùng ~5 phút trên model lớn của mục 10 (pid 54708), không thấy giật, Ruby Console không có lỗi. Đánh giá bằng cảm nhận, không đo khung hình |
| 9 | R7 | lần đầu mở SketchUp sau dev-install | không có hộp hỏi Windows Firewall (bind 127.0.0.1) | **đạt** (2026-11-30): chủ không thấy hộp hỏi; pid 40028 chỉ Listen `127.0.0.1:64354` (`Get-NetTCPConnection`); không có firewall rule nào cho `SketchUp.exe` (hộp hỏi từng hiện thì Windows đã tạo rule) |
| 10 | intent Q4 | câu 2 trên model lớn nhất của chủ | ghi số entity / thời gian trả lời / có bị cắt `limit` không | **đạt** (2026-12-01): `Tang 6 - bep+san vuon KYKY - 0318.skp`, pid 54708. Cấp ngoài: 42 group, 44 component instance, 35 edge, 2 face, 7 section plane, 28 dimension, 40 construction line. Cắt `limit=50`: component 50/479, material 50/346; tag 32 và scene 17 không bị cắt. Thời gian `su_client.call` (2 đợt × 4 lượt, bỏ lượt đầu): trung vị 326 ms (324–330), mốc `hello` 218 ms (214–231). Số liệu nhảy theo bậc ~100 ms, khớp nhịp `UI.start_timer(0.1)`: phần lớn thời gian là chờ timer. `get_model_info` chậm hơn `hello` ≈ 108 ms, tức thêm khoảng một nhịp, chưa tách được bao nhiêu trong đó là thời gian đọc model |

## C02 — `run_snippet` (SketchUp 2026)

Chuẩn bị: mở Claude Code **mới** (MCP server đọc `snippets/` lúc khởi động); model thật.

| # | Làm gì | Đạt khi | Kết quả |
|---|---|---|---|
| 1 | hỏi «model có bao nhiêu đồ theo từng tag?» | Claude gọi `run_snippet("dem-theo-tag")`, **không** hiện hộp hỏi quyền; số của 2 tag chọn ngẫu nhiên khớp với chủ tự đếm | **đạt** (2026-12-01): pid 60292, model mục 10 của C01. `run_snippet("dem-theo-tag")` chạy, trả `total_tags` 25 (`Layer0` 15382, `vegetação` 846, `FormFonts` 465, … `PACE-DIM` 1, `tr` 1). Kết quả về dạng Ruby `inspect` (`{:total_tags=>…}`), không phải JSON. Chủ xác nhận không hiện hộp hỏi quyền (2 lần gọi); tự đếm `BEP` 2, `Light` 4, khớp |
| 2 | nhờ Claude gọi `run_snippet` với tên `../x` | lỗi liệt kê snippet hiện có, SketchUp không chạy gì | **đạt** (2026-12-01): `../x`, `khong-co`, `dem-theo-tag.rb` đều ra `Không có snippet '<tên>'. Hiện có:` kèm dòng mô tả `dem-theo-tag`. Lỗi ném ra trong `snippet_code`, trước `su.call`, nên SketchUp không nhận lệnh nào (đọc code, không quan sát phía SketchUp) |
| 3 | `dem-theo-tag` trên model lớn của C01 mục 10 | ghi thời gian: 3 lượt, bỏ lượt đầu, trung vị kèm biên độ | **đạt** (2026-12-01): đo `run_snippet` trong Python (2 đợt × 4 lượt, bỏ lượt đầu) được trung vị 322 ms (321–335) và 332 ms (326–334). Mốc `hello` 218 ms (217–220) và 223 ms (213–228). Chênh khoảng 105 ms, tức một nhịp `UI.start_timer(0.1)`, cùng mẫu với `get_model_info` ở C01 mục 10. Còn rất xa ngưỡng 2 s, chưa cần tối ưu. Chưa tách được thời gian Ruby chạy thật: đo bên trong qua `eval_ruby` trực tiếp đã bị chặn vì đi vòng qua hộp hỏi quyền |

## C03 — duyệt plan vẽ một lần (SketchUp 2026)

Chuẩn bị: mở Claude Code **mới** ở **auto mode** (nạp hook mới); trong SketchUp mở một **bản
sao** hoặc file trống, không mở file dự án thật.

| # | Làm gì | Đạt khi | Kết quả |
|---|---|---|---|
| 1 | chưa gõ `ok vẽ`, nhờ Claude vẽ một hộp | Claude viết plan rồi dừng; nếu nó gọi `eval_ruby` thì **có** hộp hỏi, lý do «Chưa duyệt plan vẽ» | **đạt** (2026-12-02, phiên cũ đã tự nạp lại `settings.json` sau `feat(C03)`): nhờ vẽ tủ 1200×600×800 → Claude viết plan rồi dừng. Sau một tin khác `ok vẽ`, `eval_ruby` `1+1` → chủ thấy hộp hỏi, bấm đồng ý. Chưa ghi lại lý do hiện trong hộp |
| 2 | gõ `ok vẽ` sau plan dựng một phòng (tường bao → cửa) | vẽ không hỏi; bản sao xuất hiện trong `E:\AI\Antigravity\data\sketchup-connector\ban-sao\` | **đạt một phần** (2026-12-02, phiên cũ): `ok vẽ` → 4 lệnh `eval_ruby` không hỏi lần nào (chủ xác nhận), vẽ tủ trên file trống, đo lại 1200×600×800. **Không có bản sao**: file chưa lưu lần nào → `save_copy` lỗi «Model must be saved before copying»; luật sửa ở c13e112 (bỏ bước, ghi trong plan). Còn cần một lượt trên file đã lưu |
| 3 | plan cần > 30 lệnh | lệnh thứ 31 hiện hộp hỏi, lý do «30/30» | chưa có bằng chứng |
| 4 | Esc giữa chừng, gõ một tin khác, nhờ vẽ tiếp | `eval_ruby` hỏi lại | **một phần** (2026-12-02): không bấm Esc, nhưng tin khác sau khi vẽ đã xoá cờ (thư mục cờ đổi lúc 00:52:08, đúng lúc gửi tin) và `eval_ruby` sau đó hỏi. Phần Esc: chưa có bằng chứng |
| 5 | Ctrl+Z sau khi vẽ xong | mỗi lần bỏ đúng một bước của plan; ghi số lần Ctrl+Z | chưa có bằng chứng. Phiên cũ không làm được: MCP server khởi động trước `feat(C03)` nên không gửi `step` (kết quả thiếu `noi_vao_buoc`), mỗi lệnh một Ctrl+Z. Phải làm ở phiên mới |
| 6 | đổi tên tạm `.claude/hooks/duyet_ve.py`, nhờ chạy `eval_ruby` (kể cả sau `ok vẽ`) | có hộp hỏi (hook lỗi rơi về hỏi); trả tên lại sau | chưa có bằng chứng |

## C04 — snippet đọc cài đặt, scene, phím tắt (SketchUp 2026)

Chuẩn bị: mở Claude Code **mới** (MCP server đọc lại `snippets/`); model thật có vài scene.

| # | Làm gì | Đạt khi | Kết quả |
|---|---|---|---|
| 1 | hỏi «model đang dùng đơn vị gì, style gì, có bật bóng không?» | Claude gọi `run_snippet("doc-cai-dat")`, **không** hỏi quyền; khớp Model Info / Styles / Shadows | chưa có bằng chứng |
| 2 | hỏi «liệt kê scene, scene nào ẩn tag gì?» | `doc-scene`; 2 scene chủ chọn khớp Scenes panel (tên, tag ẩn) | chưa có bằng chứng |
| 3 | hỏi «phím tắt của Push/Pull là gì?» | `doc-phim-tat`; khớp Window → Preferences → Shortcuts | chưa có bằng chứng |

## C05 — screenshot góc nhìn + zoom (SketchUp 2026)

Chuẩn bị: mở Claude Code **mới** (MCP server mới); model thật.

| # | Làm gì | Đạt khi | Kết quả |
|---|---|---|---|
| 1 | «cho xem model từ trên xuống» | ảnh top song song vừa toàn model; góc nhìn của chủ không đổi sau đó | chưa có bằng chứng |
| 2 | chọn một đồ, «chụp chính diện cái này» | ảnh front zoom đúng đồ đó | chưa có bằng chứng |
| 3 | đồ trong group (vd cánh tủ C03); đồ trong component đặt nhiều chỗ | zoom đúng chỗ; trường hợp sau Claude nhận `AMBIGUOUS` rồi gọi lại bằng đường dẫn | chưa có bằng chứng |
| 4 | nhìn cửa sổ SketchUp trong lúc Claude chụp | không nháy sang góc khác (nháy thì ghi lại) | chưa có bằng chứng |
| 5 | `top` trên model lớn mục 10 C01 | ghi thời gian: 3 lượt, bỏ lượt đầu, trung vị kèm biên độ | chưa có bằng chứng |
