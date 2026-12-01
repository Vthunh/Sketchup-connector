# Liệt kê scene (page) của model: tên, mô tả, camera, style, tag bị ẩn trong scene, scene lưu những thuộc tính gì, thời gian chuyển cảnh.
# args: limit (số scene, mặc định 50), ten (chỉ scene có tên chứa chuỗi này, không phân biệt hoa thường). Toạ độ mm; tag ẩn cắt ở 50 mỗi scene.
# Trả { total:, dang_chon:, items: [{ ten:, mo_ta:, camera: { eye:, target:, perspective: }, style:, tag_an: { total:, items: }, luu: { use_camera: ... }, transition_time:, delay_time: }] }.
pages = Sketchup.active_model.pages
ten = args["ten"].to_s.downcase
chon = pages.select { |p| p.name.downcase.include?(ten) }
limit = args["limit"].to_i.positive? ? args["limit"].to_i : 50
mm = ->(pt) { pt.to_a.map { |c| c.to_mm.round(1) } }
flags = %i[use_camera? use_hidden_layers? use_rendering_options? use_section_planes? use_shadow_info?
           use_style? use_axes? use_hidden_geometry? use_hidden_objects?]
items = chon.first(limit).map do |p|
  an = (p.layers || []).map(&:name)
  {
    ten: p.name, mo_ta: p.description,
    camera: { eye: mm.call(p.camera.eye), target: mm.call(p.camera.target), perspective: p.camera.perspective? },
    style: p.style&.name,
    tag_an: { total: an.size, items: an.first(50) },
    luu: flags.select { |f| p.respond_to?(f) }.to_h { |f| [f.to_s.delete("?").to_sym, p.send(f)] },
    transition_time: p.transition_time, delay_time: p.delay_time
  }
end
{ total: chon.size, dang_chon: pages.selected_page&.name, items: items }
