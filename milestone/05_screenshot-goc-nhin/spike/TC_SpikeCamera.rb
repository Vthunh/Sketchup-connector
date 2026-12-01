require "testup/testcase"
require "json"
require "tmpdir"

class TC_SpikeCamera < TestUp::TestCase
  LOG = File.join(__dir__, "ket-qua.jsonl")

  class Dem < Sketchup::ModelObserver
    attr_reader :n
    def initialize = (super; @n = 0)
    def onTransactionCommit(_m) = @n += 1
    def onTransactionUndo(_m) = @n += 1
    def onTransactionRedo(_m) = @n += 1
  end

  def setup
    @m = Sketchup.active_model
    @m.entities.clear!
    @v = @m.active_view
    @dem = Dem.new
    @m.add_observer(@dem)
    @v.camera = Sketchup::Camera.new([3000.mm, -3000.mm, 2000.mm], [0, 0, 0], [0, 0, 1])
  end

  def teardown = @m.remove_observer(@dem)

  def record(h) = File.open(LOG, "a") { |f| f.puts(h.to_json) }
  def eye = @v.camera.eye.to_a.map { |c| c.to_mm.round }
  def cpoints = @m.entities.grep(Sketchup::ConstructionPoint).size

  def hop(w = 1000)
    g = @m.entities.add_group
    f = g.entities.add_face([0, 0, 0], [w.mm, 0, 0], [w.mm, w.mm, 0], [0, w.mm, 0])
    f.reverse! if f.normal.z < 0
    f.pushpull(w.mm)
    g.material = "red"
    g
  end

  def op_cpoint
    @m.start_operation("A", true); @m.entities.add_cpoint([1, 2, 3]); @m.commit_operation
  end

  # 1 + 2: đổi camera có vào undo? có bị đếm như transaction?
  %w[camera zoom_extents zoom_entity].each do |kieu|
    define_method("test_1_undo_#{kieu}") do
      g = hop
      op_cpoint
      truoc = eye; n0 = @dem.n
      case kieu
      when "camera" then @v.camera = Sketchup::Camera.new([0, 0, 10_000.mm], [0, 0, 0], [0, 1, 0])
      when "zoom_extents" then @v.zoom_extents
      when "zoom_entity" then @v.zoom(g)
      end
      sau = eye; n1 = @dem.n
      Sketchup.undo
      record(ca: "1 undo sau #{kieu}", eye_truoc: truoc, eye_sau_doi: sau, eye_sau_undo: eye,
             cpoint_sau_undo: cpoints, mong: "cpoint 0 = camera khong vao undo",
             transaction_dem_khi_doi_camera: n1 - n0)
      assert(true)
    end
  end

  # 3: view.camera trả bản sao hay camera sống?
  def test_3_camera_song
    c = @v.camera
    e0 = c.eye.to_a.map { |x| x.to_mm.round }
    @v.camera = Sketchup::Camera.new([0, 0, 10_000.mm], [0, 0, 0], [0, 1, 0])
    record(ca: "3 view.camera song?", c_eye_truoc: e0, c_eye_sau_khi_doi_view: c.eye.to_a.map { |x| x.to_mm.round }, view_eye: eye)
    assert(true)
  end

  # 4 + 5: write_image ngay sau đổi camera có đúng góc mới? đổi camera có tức thì?
  def mau_khac_nen(path)
    bg = @m.rendering_options["BackgroundColor"].to_a.first(3)
    rep = Sketchup::ImageRep.new(path)
    cols = rep.colors
    khac = cols.count { |c| c.to_a.first(3).zip(bg).sum { |a, b| (a - b).abs } > 30 }
    (100.0 * khac / cols.size).round(1)
  end

  def chup(ten)
    p = File.join(Dir.tmpdir, "spike_cam_#{ten}_#{rand(1e9.to_i)}.png")
    @v.write_image(filename: p, width: 400, height: 300, antialias: false)
    r = mau_khac_nen(p)
    File.delete(p)
    r
  end

  def test_4_write_image_ngay
    hop(1000)
    @v.camera = Sketchup::Camera.new([0, -50_000.mm, 500.mm], [0, -100_000.mm, 500.mm], [0, 0, 1]) # nhìn ra xa
    xa_eye = eye
    a = chup("xa")
    @v.camera = Sketchup::Camera.new([500.mm, -3000.mm, 500.mm], [500.mm, 500.mm, 500.mm], [0, 0, 1]) # nhìn thẳng vào hộp
    gan_eye = eye
    b = chup("gan")
    top = Sketchup::Camera.new([500.mm, 500.mm, 10_000.mm], [500.mm, 500.mm, 0], [0, 1, 0])
    top.perspective = false
    top.height = 3000.mm
    @v.camera = top
    c = chup("top")
    @v.zoom_extents
    d = chup("zoom_extents")
    record(ca: "4 % pixel khac nen ngay sau doi camera", nhin_ra_xa: a, nhin_vao_hop: b, top_song_song: c, sau_zoom_extents: d,
           eye_ngay_sau_set_xa: xa_eye, eye_ngay_sau_set_gan: gan_eye, persp_sau_top: @v.camera.perspective?,
           persp_sau_zoom_extents: @v.camera.perspective?)
    assert(true)
  end

  # 6: trả camera về bản sao đã lưu: có khớp hết (song song / height / fov)?
  def test_6_tra_lai
    top = Sketchup::Camera.new([1.mm, 2.mm, 5000.mm], [1.mm, 2.mm, 0], [0, 1, 0]); top.perspective = false; top.height = 1234.mm
    @v.camera = top
    c = @v.camera
    luu = Sketchup::Camera.new(c.eye, c.target, c.up, c.perspective?, c.fov)
    luu.perspective = c.perspective?
    luu.height = c.height unless c.perspective?
    @v.camera = Sketchup::Camera.new([0, -9000.mm, 0], [0, 0, 0], [0, 0, 1])
    @v.zoom_extents
    @v.camera = luu
    k = @v.camera
    record(ca: "6 tra lai camera", eye: eye, persp: k.perspective?, height_mm: (k.perspective? ? nil : k.height.to_mm.round(1)),
           mong: { eye: [1, 2, 5000], persp: false, height_mm: 1234.0 })
    assert(true)
  end
end
