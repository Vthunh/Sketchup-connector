require "sketchup.rb"
require "extensions.rb"

module VThunh
  module SUConnector
    unless file_loaded?(__FILE__)
      ex = SketchupExtension.new("SU Connector", File.join(__dir__, "su_connector", "main"))
      ex.description = "Cho Claude đọc model đang mở qua MCP (chỉ 127.0.0.1)."
      ex.version = "0.1.0" # lặp version.rb vì loader không nạp file khác; TC_Protocol kiểm khớp
      ex.creator = "vthunh"
      Sketchup.register_extension(ex, true)
      file_loaded(__FILE__)
    end
  end
end
