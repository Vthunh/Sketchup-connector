require "testup/testcase"

class TC_Smoke < TestUp::TestCase
  def test_active_model_exists
    refute_nil(Sketchup.active_model)
  end

  def test_sketchup_2026_or_newer
    assert_operator(Sketchup.version.to_i, :>=, 26, "Sketchup.version = #{Sketchup.version}")
  end
end
