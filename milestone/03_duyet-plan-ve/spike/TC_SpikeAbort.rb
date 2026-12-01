require "testup/testcase"
require "json"

# eval_ruby lỗi → abort_operation. Op bị abort đang transparent (nối vào lệnh trước) thì lệnh trước còn không?
class TC_SpikeAbort < TestUp::TestCase
  LOG = File.join(__dir__, "ket-qua.jsonl")

  def setup
    @m = Sketchup.active_model
    @m.entities.clear!
  end

  def count = @m.entities.grep(Sketchup::ConstructionPoint).size

  def test_a1_abort_transparent
    @m.start_operation("Claude: tuong", true); @m.entities.add_cpoint([1, 1, 0]); @m.commit_operation
    @m.start_operation("Claude: tuong", true, false, true); @m.entities.add_cpoint([2, 2, 0]); @m.abort_operation
    after_abort = count
    @m.start_operation("Claude: tuong", true, false, true); @m.entities.add_cpoint([3, 3, 0]); @m.commit_operation
    b = count; Sketchup.undo; a = count
    File.open(LOG, "a") { |f| f.puts({ ca: "a1 lenh 1 ok, lenh 2 transparent abort, lenh 3 transparent ok", sau_abort: after_abort, mong_sau_abort: 1, truoc_undo: b, sau_1_undo: a, mong: 0 }.to_json) }
    assert(true)
  end
end
