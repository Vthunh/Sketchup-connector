# Nguồn duy nhất của số phiên bản. Chủ tăng khi phát hành, agent không tự tăng.
module VThunh
  module SUConnector
    VERSION = "0.1.0".freeze
    # Đổi khi giao thức JSON với mcp/ đổi; phải khớp PROTOCOL_VERSION ở mcp/su_client.py.
    PROTOCOL_VERSION = 1
  end
end
