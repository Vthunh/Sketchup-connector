require "testup/testcase"
require "json"
require "socket"
require File.expand_path("../../extension/su_connector/server", __dir__)

class TC_Protocol < TestUp::TestCase
  S = VThunh::SUConnector::Server
  EXT = File.expand_path("../../extension", __dir__)

  def call(hash, token = "t")
    JSON.parse(S.handle_line(JSON.generate(hash), token))
  end

  def test_ok_echoes_id
    r = call({ "id" => 7, "token" => "t", "cmd" => "hello" })
    assert_equal(7, r["id"])
    assert_equal(true, r["ok"])
    assert_equal(VThunh::SUConnector::PROTOCOL_VERSION, r["result"]["protocol"])
  end

  def test_bad_token
    r = call({ "id" => 1, "token" => "sai", "cmd" => "hello" })
    assert_equal("BAD_TOKEN", r["error"]["code"])
  end

  def test_missing_token
    assert_equal("BAD_TOKEN", call({ "id" => 1, "cmd" => "hello" })["error"]["code"])
  end

  def test_unknown_command_keeps_id
    r = call({ "id" => 3, "token" => "t", "cmd" => "xoa_het" })
    assert_equal(3, r["id"])
    assert_equal("UNKNOWN_CMD", r["error"]["code"])
  end

  def test_bad_json
    r = JSON.parse(S.handle_line("{khong phai json", "t"))
    assert_equal("BAD_JSON", r["error"]["code"])
  end

  def test_loader_version_matches_version_rb
    loader = File.read(File.join(EXT, "su_connector.rb"))
    assert_match(/ex\.version = "#{Regexp.escape(VThunh::SUConnector::VERSION)}"/, loader)
  end

  # Cần extension đã nạp khi SketchUp khởi động (scripts\dev-install.ps1).
  def test_server_listening_and_registered
    refute_nil(S.port, "Server chưa chạy: đã chạy scripts\\dev-install.ps1 chưa?")
    reg = JSON.parse(File.read(VThunh::SUConnector::Registry.path))
    assert_equal(Process.pid, reg["pid"])
    assert_equal(S.port, reg["port"])
    assert_equal(S.token, reg["token"])
    TCPSocket.new("127.0.0.1", S.port).close
  end
end
