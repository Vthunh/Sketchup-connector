require "testup/testcase"
require File.expand_path("../../extension/su_connector/commands", __dir__)

class TC_Commands < TestUp::TestCase
  C = VThunh::SUConnector::Commands
  CommandError = VThunh::SUConnector::CommandError

  def setup
    @model = Sketchup.active_model
    @model.selection.clear
    @model.entities.clear!
    @model.definitions.purge_unused
    @model.layers.purge_unused
    @model.materials.purge_unused

    tag_a = @model.layers.add("Tag A")
    @model.layers.add("Tag B")
    red = @model.materials.add("Đỏ")

    @g1 = @model.entities.add_group
    box(@g1.entities, 100, 50, 30)
    @g1.name = "Hộp 1"
    @g1.layer = tag_a
    @g1.material = red

    g2 = @model.entities.add_group
    box(g2.entities, 10, 10, 10)

    chair = @model.definitions.add("Ghế")
    box(chair.entities, 20, 20, 40)
    2.times { |i| @model.entities.add_instance(chair, Geom::Transformation.new([500 * (i + 1), 0, 0])) }
  end

  def box(entities, w, d, h)
    face = entities.add_face([0, 0, 0], [w, 0, 0], [w, d, 0], [0, d, 0])
    face.reverse! if face.normal.z < 0
    face.pushpull(h)
  end

  def test_hello
    r = C.call("hello", {})
    assert_equal(1, r[:protocol])
    assert_equal(Sketchup.version, r[:sketchup])
    %w[hello get_model_info get_selection screenshot eval_ruby].each do |cmd|
      assert_includes(r[:commands], cmd)
    end
  end

  def test_unknown_command
    e = assert_raises(CommandError) { C.call("khong_co", {}) }
    assert_equal("UNKNOWN_CMD", e.code)
  end

  def test_model_info_counts
    r = C.call("get_model_info", {})
    assert_equal(2, r[:counts]["Group"])
    assert_equal(2, r[:counts]["ComponentInstance"])
    assert_equal(["Ghế"], r[:components][:items])
    assert_equal(["Đỏ"], r[:materials][:items])
    assert_equal(3, r[:tags][:total]) # Untagged + Tag A + Tag B
    assert_includes(r[:tags][:items], "Tag A")
  end

  def test_model_info_limit_keeps_total
    r = C.call("get_model_info", { "limit" => 1 })
    assert_equal(1, r[:tags][:items].size)
    assert_equal(3, r[:tags][:total])
  end

  def test_selection_empty
    r = C.call("get_selection", {})
    assert_equal(0, r[:total])
    assert_equal([], r[:items])
  end

  def test_selection_group
    @model.selection.add(@g1)
    r = C.call("get_selection", {})
    assert_equal(1, r[:total])
    item = r[:items].first
    assert_equal("Group", item[:type])
    assert_equal("Hộp 1", item[:name])
    assert_equal("Tag A", item[:tag])
    assert_equal("Đỏ", item[:material])
    assert_equal(@g1.persistent_id, item[:persistent_id])
    assert_equal([100, 50, 30].map { |v| Sketchup.format_length(v) }, item[:size])
  end

  def test_selection_limit_keeps_total
    @model.entities.each { |e| @model.selection.add(e) }
    r = C.call("get_selection", { "limit" => 2 })
    assert_equal(2, r[:items].size)
    assert_equal(4, r[:total])
  end

  def test_screenshot_writes_png
    r = C.call("screenshot", { "width" => 400 })
    assert(File.exist?(r[:path]), "không có file #{r[:path]}")
    assert_equal("\x89PNG".b, File.binread(r[:path], 4))
  ensure
    File.delete(r[:path]) if r && File.exist?(r[:path])
  end

  def test_eval_ruby_returns_inspect
    assert_equal("2", C.call("eval_ruby", { "code" => "1 + 1" })[:result])
  end

  def test_eval_ruby_truncates
    r = C.call("eval_ruby", { "code" => "'a' * 30_000" })
    assert_operator(r[:result].size, :<=, C::MAX_RESULT + 100)
  end

  def test_eval_ruby_one_undo_reverts_all
    before = @model.entities.size
    C.call("eval_ruby", { "code" => "m = Sketchup.active_model; 3.times { m.entities.add_group.entities.add_cpoint([0,0,0]) }" })
    assert_equal(before + 3, @model.entities.size)
    Sketchup.undo
    assert_equal(before, @model.entities.size)
  end

  def test_eval_ruby_error_leaves_model_unchanged
    before = @model.entities.size
    e = assert_raises(CommandError) do
      C.call("eval_ruby", { "code" => "Sketchup.active_model.entities.add_cpoint([0,0,0]); raise 'loi co y'" })
    end
    assert_equal("RUBY_ERROR", e.code)
    assert_match(/loi co y/, e.message)
    assert_equal(before, @model.entities.size)
  end

  # --- C03: step = một bước của plan vẽ, một Ctrl+Z bỏ trọn bước ---------------

  ADD_CPOINT = "Sketchup.active_model.entities.add_cpoint([rand(1000), rand(1000), 0])".freeze

  def cpoints = @model.entities.grep(Sketchup::ConstructionPoint).size

  def ve(step, code = ADD_CPOINT) = C.call("eval_ruby", { "code" => code, "step" => step })

  def chu_thao_tac
    @model.start_operation("Chủ", true)
    @model.entities.add_cpoint([5, 5, 5])
    @model.commit_operation
  end

  def test_step_cung_buoc_mot_undo
    r = [ve("tuong"), ve("tuong"), ve("tuong")]
    assert_equal([false, true, true], r.map { |x| x[:noi_vao_buoc] })
    assert_equal([1, 2, 3], r.map { |x| x[:so_lenh_trong_buoc] })
    assert_equal("tuong", r.last[:step])
    Sketchup.undo
    assert_equal(0, cpoints)
  end

  def test_step_hai_buoc_hai_undo
    ve("tuong"); ve("tuong"); ve("cua"); ve("cua")
    Sketchup.undo
    assert_equal(2, cpoints)
    Sketchup.undo
    assert_equal(0, cpoints)
  end

  def test_step_khong_noi_vao_thao_tac_cua_chu
    ve("tuong")
    chu_thao_tac
    refute(ve("tuong")[:noi_vao_buoc])
    Sketchup.undo
    assert_equal(2, cpoints) # chỉ mất lệnh Claude sau, thao tác của chủ còn
  end

  def test_step_khong_noi_sau_undo
    ve("tuong"); ve("tuong")
    Sketchup.undo
    refute(ve("tuong")[:noi_vao_buoc])
  end

  def test_step_loi_giua_buoc_hoan_tac_ca_buoc
    ve("cua") # bước trước, phải còn
    ve("tuong"); ve("tuong")
    e = assert_raises(CommandError) { ve("tuong", "#{ADD_CPOINT}; raise 'loi co y'") }
    assert_equal("RUBY_ERROR", e.code)
    assert_match(/loi co y/, e.message)
    assert_match(/hoàn tác cả bước `tuong` \(3 lệnh\)/, e.message)
    assert_equal(1, cpoints)
    refute(ve("tuong")[:noi_vao_buoc]) # bước đã mất, lệnh sau mở bước mới
  end

  def test_step_loi_o_lenh_dau_khong_bao_ca_buoc
    e = assert_raises(CommandError) { ve("tuong", "raise 'loi co y'") }
    refute_match(/cả bước/, e.message)
  end

  def test_khong_step_khong_noi
    ve("tuong")
    r = C.call("eval_ruby", { "code" => ADD_CPOINT })
    refute(r.key?(:noi_vao_buoc))
    Sketchup.undo
    assert_equal(1, cpoints)
  end

  def test_save_copy_trong_eval_ruby
    path = File.join(Dir.tmpdir, "su_connector_ban_sao_#{rand(1_000_000_000)}.skp")
    r = C.call("eval_ruby", { "code" => "Sketchup.active_model.save_copy(#{path.inspect})" })
    assert_equal("true", r[:result])
    assert(File.exist?(path))
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  # --- C05: screenshot góc nhìn + zoom, luôn trả lại camera ---------------------------

  GOC_SONG_SONG = %w[top bottom front back left right].freeze

  def view = @model.active_view

  def nhin_cho_trong
    view.camera = Sketchup::Camera.new([0, -50_000.mm, 500.mm], [0, -100_000.mm, 500.mm], [0, 0, 1])
  end

  def cam_tuple(c = view.camera)
    [c.eye, c.target, c.up].map { |p| p.to_a.map { |x| x.round(6) } } +
      [c.perspective?, c.perspective? ? c.fov.round(6) : c.height.round(6)]
  end

  def hop_xa(x_mm)
    g = @model.entities.add_group
    f = g.entities.add_face([0, 0, 0], [1000.mm, 0, 0], [1000.mm, 1000.mm, 0], [0, 1000.mm, 0])
    f.reverse! if f.normal.z < 0
    f.pushpull(1000.mm)
    g.transformation = Geom::Transformation.translation([x_mm.mm, 0, 0])
    g.material = "red" # mặt trắng mặc định trùng nền trắng: % pixel chỉ đếm được cạnh
    g
  end

  # % pixel khác màu nền của ảnh screenshot (xoá file sau khi đọc)
  def chup_phan_tram(args)
    r = C.call("screenshot", { "width" => 400 }.merge(args))
    bg = @model.rendering_options["BackgroundColor"].to_a.first(3)
    cols = Sketchup::ImageRep.new(r[:path]).colors
    khac = cols.count { |c| c.to_a.first(3).zip(bg).sum { |a, b| (a - b).abs } > 30 }
    (100.0 * khac / cols.size)
  ensure
    File.delete(r[:path]) if r && File.exist?(r[:path])
  end

  def test_camera_cho_7_goc
    hop_xa(0)
    khung = C.khung(@model, "model")
    GOC_SONG_SONG.each { |g| refute(C.camera_cho(view, g, khung).perspective?, g) }
    assert(C.camera_cho(view, "iso", khung).perspective?)
    huong = ->(g) { c = C.camera_cho(view, g, khung); (c.eye - c.target).normalize.to_a.map { |x| x.round(3) } }
    assert_equal([0.0, 0.0, 1.0], huong.call("top"))
    assert_equal([0.0, -1.0, 0.0], huong.call("front"))
    assert_equal([-1.0, 0.0, 0.0], huong.call("left"))
  end

  def test_screenshot_goc_chup_duoc_do_va_tra_lai_camera
    @model.entities.clear! # fixture có ghế cách ~25 m: zoom "model" làm hộp 1 m quá nhỏ để đo
    hop_xa(5000)
    nhin_cho_trong
    truoc = cam_tuple
    assert_operator(chup_phan_tram({}), :<, 1) # đối chứng: góc hiện tại không thấy hộp
    (GOC_SONG_SONG + ["iso"]).each do |g|
      assert_operator(chup_phan_tram({ "goc" => g }), :>, 5, g)
      assert_equal(truoc, cam_tuple, "camera không trả lại sau goc=#{g}")
    end
  end

  def test_screenshot_zoom_do_long_dung_cho
    cha = @model.entities.add_group
    con = cha.entities.add_group
    f = con.entities.add_face([0, 0, 0], [100.mm, 0, 0], [100.mm, 100.mm, 0], [0, 100.mm, 0])
    f.reverse! if f.normal.z < 0
    f.pushpull(100.mm)
    con.material = "red"
    cha.transformation = Geom::Transformation.translation([20_000.mm, 0, 0])
    tam = C.khung(@model, con.persistent_id).center.to_a.map { |x| x.to_mm.round }
    assert_equal([20_050, 50, 50], tam)
    nhin_cho_trong
    truoc = cam_tuple
    assert_operator(chup_phan_tram({ "zoom" => con.persistent_id }), :>, 5)
    assert_operator(chup_phan_tram({ "zoom" => con.persistent_id.to_s, "goc" => "top" }), :>, 5)
    assert_equal(truoc, cam_tuple)
  end

  def test_screenshot_zoom_mo_ho
    @model.entities.clear! # "Hộp 1" của fixture (≈2.5 m, ở gốc) trùm lên hộp 100 mm, che khuất khi zoom
    d = @model.definitions.add("Tủ C05")
    con = d.entities.add_group
    con.entities.add_face([0, 0, 0], [100.mm, 0, 0], [100.mm, 100.mm, 0], [0, 100.mm, 0]).pushpull(-100.mm)
    con.material = "red"
    t1 =@model.entities.add_instance(d, Geom::Transformation.new)
    @model.entities.add_instance(d, Geom::Transformation.translation([3000.mm, 0, 0]))
    e = assert_raises(CommandError) { C.call("screenshot", { "zoom" => con.persistent_id }) }
    assert_equal("AMBIGUOUS", e.code)
    assert_equal(2, e.message.scan(/\d+\.\d+/).size, e.message)
    duong = "#{t1.persistent_id}.#{con.persistent_id}"
    assert_includes(e.message, duong)
    assert_operator(chup_phan_tram({ "zoom" => duong }), :>, 5)
  end

  def test_screenshot_loi_van_tra_lai_camera
    nhin_cho_trong
    truoc = cam_tuple
    e = assert_raises(CommandError) { C.call("screenshot", { "zoom" => 987_654_321 }) }
    assert_equal("NOT_FOUND", e.code)
    e = assert_raises(CommandError) { C.call("screenshot", { "goc" => "xien" }) }
    assert_equal("BAD_ARG", e.code)
    assert_match(/top.*iso/m, e.message)
    e = assert_raises(CommandError) { C.call("screenshot", { "zoom" => @model.layers["Tag A"].persistent_id }) }
    assert_equal("BAD_ARG", e.code)
    assert_equal(truoc, cam_tuple)
  end

  def test_screenshot_goc_khong_vao_undo
    hop_xa(0)
    @model.start_operation("cpoint", true)
    @model.entities.add_cpoint([1, 2, 3])
    @model.commit_operation
    chup_phan_tram({ "goc" => "top" })
    Sketchup.undo
    assert_equal(0, cpoints)
  end
end
