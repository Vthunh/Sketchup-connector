require "sketchup.rb"
require File.join(__dir__, "server")

module VThunh
  module SUConnector
    unless file_loaded?(__FILE__)
      Server.start
      file_loaded(__FILE__)
    end
  end
end
