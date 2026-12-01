require "testup/testcase"
require "json"

class TC_SpikeTransparent < TestUp::TestCase
  LOG = File.join(__dir__, "ket-qua.jsonl")

  def setup
    @m = Sketchup.active_model
    @m.entities.clear!
  end

  def op(name, transparent = false)
    @m.start_operation(name, true, false, transparent)
    @m.entities.add_cpoint([rand(1000), rand(1000), 0])
    @m.commit_operation
  end

  def count = @m.entities.grep(Sketchup::ConstructionPoint).size

  def record(name, before, after, expect)
    File.open(LOG, "a") { |f| f.puts({ ca: name, truoc_undo: before, sau_1_undo: after, mong: expect }.to_json) }
  end

  # (1) đối chứng: 3 op thường, undo 1 lần → còn 2
  def test_1_doi_chung
    op("A"); op("B"); op("C")
    b = count; Sketchup.undo; a = count
    record("1 doi chung 3 op thuong", b, a, 2)
    assert_equal(2, a)
  end

  # (2) A thường, B transparent (cùng bước), undo 1 lần → mong còn 0
  def test_2_cung_buoc
    op("Buoc tuong 1"); op("Buoc tuong 2", true); op("Buoc tuong 3", true)
    b = count; Sketchup.undo; a = count
    record("2 ba lenh cung buoc (2 sau transparent)", b, a, 0)
    assert_equal(0, a)
  end

  # (3) Claude A, chủ thao tác U (op thường), Claude B transparent → undo 1 lần mất gì?
  def test_3_xen_giua
    op("Claude A"); op("Chu U"); op("Claude B", true)
    b = count; Sketchup.undo; a = count
    record("3 Claude A, chu U, Claude B transparent", b, a, "1 neu B gop vao U; 2 neu chi mat B")
    assert(true)
  end

  # (4) bước mới sau bước cũ: A, A' transparent, rồi C thường → undo 1 lần còn 2, undo nữa còn 0
  def test_4_hai_buoc
    op("Tuong 1"); op("Tuong 2", true); op("Cua 1"); op("Cua 2", true)
    b = count; Sketchup.undo; a1 = count; Sketchup.undo; a2 = count
    record("4 hai buoc x 2 lenh, undo 2 lan", b, [a1, a2], [2, 0])
    assert_equal([2, 0], [a1, a2])
  end
end
