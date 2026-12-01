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
end
