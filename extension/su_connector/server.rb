require "socket"
require "json"
require "securerandom"
require File.join(__dir__, "commands")
require File.join(__dir__, "registry")

module VThunh
  module SUConnector
    # Socket chạy trên luồng chính bằng UI.start_timer: Ruby API của SketchUp không an
    # toàn khi gọi từ Thread. Không gán biến module ở thân module để nạp lại file không
    # làm mất tham chiếu tới server đang chạy.
    module Server
      MAX_BUFFER = 10 * 1024 * 1024

      class << self
        attr_reader :port, :token

        def start
          return if @server

          @clients = {}
          @token = SecureRandom.hex(32)
          @server = TCPServer.new("127.0.0.1", 0)
          @port = @server.addr[1]
          Registry.write(port: @port, token: @token)
          Sketchup.add_observer(Registry::AppObserver.new)
          Sketchup.active_model&.add_observer(Registry::ModelObserver.new)
          UI.start_timer(0.1, true) { tick }
        end

        # Một dòng JSON vào → một dòng JSON ra. Không chạm socket, để test gọi thẳng.
        def handle_line(line, token = @token)
          req = JSON.parse(line)
          id = req["id"]
          return error(id, "BAD_TOKEN", "Token sai") unless req["token"] == token

          JSON.generate(id: id, ok: true, result: Commands.call(req["cmd"].to_s, req["args"]))
        rescue JSON::ParserError => e
          error(nil, "BAD_JSON", e.message)
        rescue CommandError => e
          error(id, e.code, e.message)
        rescue StandardError => e
          error(id, "INTERNAL", "#{e.class}: #{e.message}")
        end

        private

        def error(id, code, message)
          JSON.generate(id: id, ok: false, error: { code: code, message: message })
        end

        def tick
          return if @busy # timer có thể gọi lồng khi lệnh trước còn chạy (vd hộp thoại)

          @busy = true
          accept_new
          @clients.keys.each { |client| read_client(client) }
        rescue StandardError => e
          puts "SU Connector: #{e.class}: #{e.message}"
        ensure
          @busy = false
        end

        def accept_new
          loop do
            client = @server.accept_nonblock(exception: false)
            break if client == :wait_readable

            @clients[client] = +""
          end
        end

        def read_client(client)
          data = client.read_nonblock(65_536, exception: false)
          return if data == :wait_readable
          return drop(client) if data.nil? # EOF

          buffer = @clients[client] << data
          return drop(client) if buffer.bytesize > MAX_BUFFER

          while (i = buffer.index("\n"))
            client.write("#{handle_line(buffer.slice!(0..i))}\n")
          end
        rescue IOError, SystemCallError
          drop(client)
        end

        def drop(client)
          @clients.delete(client)
          client.close unless client.closed?
        end
      end
    end
  end
end
