# Plan: C04 ba snippet chỉ đọc — cài đặt model, scene, phím tắt (2026-12-02)

Change **nhỏ** (chỉ `plan.md`): thêm 3 file `snippets/*.rb`, chạy qua `run_snippet` (C02),
**không hỏi quyền, không đổi giao thức, không sửa `mcp/` hay `extension/`**.

**Vấn đề.** Chủ muốn Claude đọc cài đặt model, giao diện hiển thị, scene và phím tắt. Hôm
nay mỗi câu như vậy phải qua `eval_ruby`, chủ bấm đồng ý mỗi lần.

**Phạm vi (chủ xác nhận 2026-12-02):** «setting» = Model Info của file đang mở (không phải
Preferences của SketchUp); «giao diện» = cách model hiển thị (style, rendering options,
camera), không phải toolbar / panel. **Sửa** (đổi cài đặt, tạo / xoá scene) chưa làm tool:
đi qua `eval_ruby` + `ok vẽ` (C03). **Cài phím tắt** không có API: Claude đề xuất, chủ tự gán.

## Ba snippet

Quy ước như C02: khối comment đầu = mô tả tool, nhận `args`, chỉ đọc, giới hạn đầu ra.

1. `snippets/doc-cai-dat.rb` — cài đặt model và hiển thị:
   - `options`: mọi OptionsProvider của `model.options` (Units, Page, Slideshow, Print, …), mỗi
     cái thành Hash khoá → giá trị (số lượng khoá cố định, không cần `limit`); kèm `don_vi`
     giải mã `LengthUnit` (in / ft / mm / cm / m / yd) như `get_model_info`;
   - `rendering_options`: mọi khoá → giá trị (`Sketchup::Color` → `[r, g, b, a]`);
   - `shadow_info`: mọi khoá → giá trị (`Time` → chuỗi ISO);
   - `style`: tên style đang dùng, tổng số style, tên các style (cắt ở `limit`, mặc định 50);
   - `camera`: eye, target, up (mm), perspective, fov.
2. `snippets/doc-scene.rb` — scene:
   - `total`, `dang_chon` (tên scene đang chọn), `items` cắt ở `limit` (mặc định 50), mỗi scene:
     tên, mô tả, camera (eye / target mm, perspective), style, tag bị ẩn trong scene (cắt ở 50,
     kèm tổng), các cờ «lưu thuộc tính» (`use_camera?`, `use_hidden_layers?`,
     `use_rendering_options?`, `use_section_planes?`, `use_shadow_info?`, `use_style?`,
     `use_axes?`, `use_hidden_geometry?`, `use_hidden_objects?` — chỉ cờ nào `respond_to?`),
     `transition_time`, `delay_time`;
   - `args["ten"]`: chỉ trả scene có tên chứa chuỗi này (không phân biệt hoa thường).
3. `snippets/doc-phim-tat.rb` — phím tắt:
   - từ `Sketchup.get_shortcuts` (mỗi dòng «phím \t lệnh»), trả `total`, `items: [[phím, lệnh], …]`
     sắp theo lệnh, cắt ở `limit` (mặc định 200);
   - `args["tim"]`: lọc theo chuỗi có trong phím hoặc lệnh (không phân biệt hoa thường).

## Files that change

- `snippets/doc-cai-dat.rb`, `snippets/doc-scene.rb`, `snippets/doc-phim-tat.rb` (mới).
- `tests/su/TC_Snippets.rb` — test riêng cho 3 snippet (xem Proof); `test_every_snippet_runs_without_error`
  có sẵn tự phủ cả 3 với `args = {}`.
- `docs/nghiem-thu.md` — mục C04. `milestone/ROADMAP.md`.

**Không đổi:** `mcp/` (mô tả `run_snippet` tự sinh từ khối comment, test C02 đã kiểm mọi
snippet có mặt trong mô tả), `extension/`, `.claude/settings.json`.

## Order of work

1. **Test fail trước** (`TC_Snippets.rb`), xác nhận fail vì chưa có file snippet — `test(C04)`.
2. Ba snippet → `scripts/check.ps1` xanh — `feat(C04)`.
3. Chủ mở phiên Claude Code mới (MCP server đọc lại `snippets/`), nghiệm thu tay — `docs(C04)`.

## Risks

- **`Sketchup.get_shortcuts` chưa đo trên 2026**: định dạng dòng (tab ngăn phím / lệnh) là theo
  tài liệu. TestUp ở bước 1 kiểm; lệch thì sửa cách tách, ghi vào plan.
- **Khoá của `rendering_options` / `shadow_info` / OptionsProvider khác nhau theo phiên bản**:
  snippet duyệt `each` / `keys` thay vì liệt kê cứng, nên bản mới thêm khoá vẫn chạy. Giá trị
  lạ (không phải số / chuỗi / bool / Color / Time) đổi bằng `to_s`.
- **Model có hàng trăm scene, mỗi scene ẩn hàng trăm tag** → đầu ra lớn. Cắt ở `limit` và 50
  tag mỗi scene, kèm tổng thật.
- **Kết quả là chuỗi `inspect` của Ruby** (như `dem-theo-tag`), không phải JSON. Claude đọc được;
  đổi sang JSON là đổi giao thức `eval_ruby`, ngoài phạm vi.
- *Đã cân nhắc, loại:* một tool MCP riêng cho mỗi việc — phải sửa cả Ruby lẫn Python và giao
  thức, trong khi snippet chỉ là một file. Một snippet gộp cả ba — đầu ra quá lớn cho câu hỏi
  chỉ về phím tắt.

## Proof

`scripts/check.ps1` xanh: `no offenses detected`, pytest như cũ (46, `test_run_snippet_description_lists_repo_snippets`
phủ 3 snippet mới), SketchUp `Success` tăng các test dưới, 0 fail / 0 lỗi / 0 skip.

`TC_Snippets.rb` (thêm helper chạy snippet trả **đối tượng Ruby**, không phải chuỗi `inspect`,
để so từng khoá; `setup` xoá mọi scene có sẵn):
- `doc-cai-dat`: có `options["UnitsOptions"]`, `don_vi` thuộc 6 đơn vị; `rendering_options` có
  khoá `EdgeColorMode` hoặc tương đương và không còn đối tượng `Sketchup::Color`; `style` có tên style đang dùng.
- `doc-scene`: tạo 2 scene, scene B ẩn `Tag A` → `total` 2, tên đúng thứ tự, scene B liệt kê
  `Tag A` trong tag bị ẩn; `{"ten" => "b"}` chỉ trả scene B; `limit: 1` trả 1 mục, `total` vẫn 2.
- `doc-phim-tat`: `total` = số dòng `Sketchup.get_shortcuts`; mỗi mục là `[phím, lệnh]` hai chuỗi;
  `{"tim" => <lệnh của mục đầu>}` trả ít nhất mục đó; `limit: 1` trả 1 mục.

Nghiệm thu tay (`docs/nghiem-thu.md` mục C04), model thật, phiên Claude Code mới:
1. «Model đang dùng đơn vị gì, style gì, có bật bóng không?» → `run_snippet("doc-cai-dat")`,
   **không hỏi**; khớp Model Info / Styles / Shadows.
2. «Liệt kê scene, scene nào ẩn tag gì?» → `doc-scene`; 2 scene chủ chọn khớp Scenes panel.
3. «Phím tắt của Push/Pull là gì?» → `doc-phim-tat`; khớp Preferences → Shortcuts.
