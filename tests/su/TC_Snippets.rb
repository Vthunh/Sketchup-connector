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
end
