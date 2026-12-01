require "testup/testcase"
require "json"
require File.expand_path("../../extension/su_connector/commands", __dir__)

# Chạy mọi file trong snippets/ đúng như run_snippet (mcp/server.py) gửi: tiền tố gán `args`
# qua JSON + base64, cùng dòng với nội dung file.
class TC_Snippets < TestUp::TestCase
  C = VThunh::SUConnector::Commands
  DIR = File.expand_path("../../snippets", __dir__)

  def setup
    @model = Sketchup.active_model
    @model.entities.clear!
    @model.definitions.purge_unused
    @model.layers.purge_unused
    tag_a = @model.layers.add("Tag A")
    tag_b = @model.layers.add("Tag B")

    chair = @model.definitions.add("Ghế")
    box(chair.entities, 20, 20, 40)
    table = @model.definitions.add("Bàn")
    box(table.entities, 100, 60, 75)
    table.entities.add_instance(chair, Geom::Transformation.new([0, 0, 0])).layer = tag_a
    table.entities.add_instance(chair, Geom::Transformation.new([50, 0, 0])) # Untagged
    3.times { |i| @model.entities.add_instance(table, Geom::Transformation.new([200 * i, 0, 0])).layer = tag_b }

    group = @model.entities.add_group
    box(group.entities, 10, 10, 10)
    group.layer = tag_a
  end

  def box(entities, w, d, h)
    face = entities.add_face([0, 0, 0], [w, 0, 0], [w, d, 0], [0, d, 0])
    face.reverse! if face.normal.z < 0
    face.pushpull(h)
  end

  def run_snippet(name, args = {})
    code = %(args = JSON.parse("#{[args.to_json].pack('m0')}".unpack1("m")); ) +
           File.read(File.join(DIR, "#{name}.rb"), encoding: "UTF-8")
    C.call("eval_ruby", { "code" => code })[:result]
  end

  def test_every_snippet_runs_without_error
    names = Dir.glob(File.join(DIR, "*.rb")).map { |f| File.basename(f, ".rb") }
    refute_empty(names)
    names.each { |n| run_snippet(n) }
  end

  def test_dem_theo_tag_counts_nested_occurrences
    untagged = @model.layers[0].name
    # Tag A: 3 ghế (1 ghế/bàn × 3 bàn) + 1 group; Untagged: 3 ghế; Tag B: 3 bàn.
    items = [["Tag A", 4], [untagged, 3], ["Tag B", 3]].sort_by { |name, n| [-n, name] } # tên Untagged tuỳ bản
    expected = { total_tags: 3, items: items }
    assert_equal(expected.inspect, run_snippet("dem-theo-tag"))
  end

  def test_dem_theo_tag_limit
    assert_equal({ total_tags: 3, items: [["Tag A", 4]] }.inspect, run_snippet("dem-theo-tag", { "limit" => 1 }))
  end

  # --- C04: chạy snippet lấy đối tượng Ruby (không qua inspect) để so từng khoá ----------

  def run_obj(snippet, args = {}) # `args` là biến cục bộ snippet đọc qua binding
    eval(File.read(File.join(DIR, "#{snippet}.rb"), encoding: "UTF-8"), binding, snippet)
  end

  def no_color?(obj)
    case obj
    when Sketchup::Color then false
    when Hash then obj.values.all? { |v| no_color?(v) }
    when Array then obj.all? { |v| no_color?(v) }
    else true
    end
  end

  def test_doc_cai_dat
    r = run_obj("doc-cai-dat")
    assert(r[:options].key?("UnitsOptions"), r[:options].keys.inspect)
    assert_includes(%w[in ft mm cm m yd], r[:don_vi])
    assert(r[:rendering_options].key?("EdgeColorMode"), r[:rendering_options].keys.inspect)
    assert(no_color?(r), "còn Sketchup::Color trong kết quả")
    assert_equal(@model.styles.active_style.name, r[:style][:dang_dung])
    assert_equal(3, r[:camera][:eye].size)
  end

  def tao_2_scene
    @model.pages.to_a.each { |p| @model.pages.erase(p) }
    tag_a = @model.layers["Tag A"]
    @model.pages.add("Scene A")
    tag_a.visible = false
    @model.pages.add("Scene B") # chụp trạng thái hiện tại: Tag A ẩn
    tag_a.visible = true
  end

  def test_doc_scene
    tao_2_scene
    r = run_obj("doc-scene")
    assert_equal(2, r[:total])
    assert_equal(["Scene A", "Scene B"], r[:items].map { |s| s[:ten] })
    refute_includes(r[:items][0][:tag_an][:items], "Tag A")
    assert_includes(r[:items][1][:tag_an][:items], "Tag A")
    assert_equal(["Scene B"], run_obj("doc-scene", { "ten" => "b" })[:items].map { |s| s[:ten] })
    one = run_obj("doc-scene", { "limit" => 1 })
    assert_equal([1, 2], [one[:items].size, one[:total]])
  end

  def test_doc_phim_tat
    raw = Sketchup.get_shortcuts
    refute_empty(raw)
    r = run_obj("doc-phim-tat")
    assert_equal(raw.size, r[:total])
    assert(r[:items].all? { |i| i.size == 2 && i.all?(String) && !i[1].empty? }, r[:items].first(3).inspect)
    lenh = r[:items].first[1]
    assert_includes(run_obj("doc-phim-tat", { "tim" => lenh })[:items], r[:items].first)
    assert_equal(1, run_obj("doc-phim-tat", { "limit" => 1 })[:items].size)
  end
end
