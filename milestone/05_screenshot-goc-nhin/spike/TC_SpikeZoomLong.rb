require "testup/testcase"
require "json"

# Đồ lồng trong group cha bị dời xa: view.zoom(con) có nhìn đúng vị trí thật (toạ độ thế giới)?
class TC_SpikeZoomLong < TestUp::TestCase
  LOG = File.join(__dir__, "ket-qua.jsonl")

  def test_zoom_long
    m = Sketchup.active_model
    m.entities.clear!
    v = m.active_view
    cha = m.entities.add_group
    con = cha.entities.add_group
    f = con.entities.add_face([0, 0, 0], [100.mm, 0, 0], [100.mm, 100.mm, 0], [0, 100.mm, 0])
    f.pushpull(-100.mm)
    cha.transformation = Geom::Transformation.translation([20_000.mm, 0, 0]) # thật: con ở x≈20000..20100
    tim = m.find_entity_by_persistent_id(con.persistent_id)
    v.camera = Sketchup::Camera.new([0, -5000.mm, 3000.mm], [0, 0, 0], [0, 0, 1])
    v.zoom(tim)
    t1 = v.camera.target.to_a.map { |c| c.to_mm.round }
    # cách sửa: zoom theo bounds đã nhân biến đổi của group cha (đường dẫn instance)
    path = Sketchup::InstancePath.new([cha, con])
    bb = Geom::BoundingBox.new
    con.definition.bounds.then { |b| 8.times { |i| bb.add(b.corner(i).transform(path.transformation)) } }
    record = { ca: "zoom vao do long", tim_thay: !tim.nil?, target_sau_zoom_con: t1,
               tam_that_mm: bb.center.to_a.map { |c| c.to_mm.round }, tam_cuc_bo_mm: con.bounds.center.to_a.map { |c| c.to_mm.round } }
    File.open(LOG, "a") { |f2| f2.puts(record.to_json) }
    assert(true)
  end
end
