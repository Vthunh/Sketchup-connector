require "testup/testcase"
require "json"

# Rào: chỉ gộp (transparent) khi operation gần nhất trên stack là của chính bước Claude đó.
class TC_SpikeGuard < TestUp::TestCase
  LOG = File.join(__dir__, "ket-qua.jsonl")

  class Dem < Sketchup::ModelObserver
    attr_reader :commits, :undos
    def initialize = (@commits = 0; @undos = 0)
    def onTransactionCommit(_m) = @commits += 1
    def onTransactionUndo(_m) = @undos += 1
    def onTransactionRedo(_m) = @undos += 1
    def sig = [@commits, @undos]
  end

  def setup
    @m = Sketchup.active_model
    @m.entities.clear!
    @dem = Dem.new
    @m.add_observer(@dem)
    @last = nil # [step, commits sau lệnh Claude gần nhất]
  end

  def teardown = @m.remove_observer(@dem)

  def claude(step)
    chain = @last && @last[0] == step && @last[1] == @dem.sig
    @m.start_operation("Claude: #{step}", true, false, chain)
    @m.entities.add_cpoint([rand(1000), rand(1000), 0])
    @m.commit_operation
    @last = [step, @dem.sig]
    chain
  end

  def user
    @m.start_operation("Chu", true)
    @m.entities.add_cpoint([rand(1000), rand(1000), 0])
    @m.commit_operation
  end

  def count = @m.entities.grep(Sketchup::ConstructionPoint).size

  def record(h) = File.open(LOG, "a") { |f| f.puts(h.to_json) }

  def test_g1_cung_buoc_khong_xen
    c0 = @dem.commits
    chains = [claude("tuong"), claude("tuong"), claude("tuong")]
    b = count; Sketchup.undo; a = count
    record(ca: "g1 3 lenh cung buoc", commits_dem_duoc: @dem.commits - c0, chains: chains, truoc: b, sau_1_undo: a, mong: 0)
    assert_equal(0, a)
  end

  def test_g2_chu_xen_giua
    chains = [claude("tuong"), (user; nil), claude("tuong")]
    b = count; Sketchup.undo; a1 = count; Sketchup.undo; a2 = count
    record(ca: "g2 Claude, chu, Claude cung buoc", chains: chains, truoc: b, sau_undo_1_2: [a1, a2], mong: [2, 1])
    assert_equal([2, 1], [a1, a2])
  end

  def test_g3_undo_giua_chung
    claude("tuong"); claude("tuong"); Sketchup.undo
    chain = claude("tuong")
    b = count; Sketchup.undo; a = count
    record(ca: "g3 chu undo giua buoc roi Claude tiep", undos_dem_duoc: @dem.undos, chain_sau_undo: chain, truoc: b, sau_1_undo: a, mong_chain: false)
    assert_equal(false, chain)
  end
end
