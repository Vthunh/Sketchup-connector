# Đọc cài đặt của model đang mở (Model Info) và cách hiển thị: đơn vị, options, rendering options (cạnh, mặt, nền, X-ray...), bóng đổ, style đang dùng, camera.
# args: limit (số tên style trả về, mặc định 50). Toạ độ camera theo mm; màu thành [r, g, b, a].
# Trả { don_vi:, options: { provider => { khoá => giá trị } }, rendering_options:, shadow_info:, style: { dang_dung:, total:, items: }, camera: { eye:, target:, up:, perspective:, fov: } }.
model = Sketchup.active_model
plain = lambda do |v|
  case v
  when Sketchup::Color then v.to_a
  when Time then v.strftime("%Y-%m-%dT%H:%M:%S%z")
  when Integer, Float, String, true, false, nil then v
  else v.to_s
  end
end
to_hash = ->(src) { src.keys.to_h { |k| [k, plain.call(src[k])] } }
limit = args["limit"].to_i.positive? ? args["limit"].to_i : 50
cam = model.active_view.camera
mm = ->(pt) { pt.to_a.map { |c| c.to_mm.round(1) } }
{
  don_vi: %w[in ft mm cm m yd][model.options["UnitsOptions"]["LengthUnit"]],
  options: model.options.to_h { |p| [p.name, to_hash.call(p)] },
  rendering_options: to_hash.call(model.rendering_options),
  shadow_info: to_hash.call(model.shadow_info),
  style: { dang_dung: model.styles.active_style.name, total: model.styles.size,
           items: model.styles.map(&:name).first(limit) },
  camera: { eye: mm.call(cam.eye), target: mm.call(cam.target), up: cam.up.to_a.map { |c| c.round(3) },
            perspective: cam.perspective?, fov: cam.perspective? ? cam.fov.round(1) : nil }
}
