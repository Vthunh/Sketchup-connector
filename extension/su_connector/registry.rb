require "json"
require "fileutils"
require "tmpdir"
require File.join(__dir__, "version")

module VThunh
  module SUConnector
    # Mỗi SketchUp đang chạy một file <pid>.json để mcp/ tìm cổng và token.
    # Đường dẫn phải khớp REGISTRY_DIR ở mcp/su_client.py.
    module Registry
      DIR = File.join(ENV.fetch("LOCALAPPDATA", Dir.tmpdir), "su-connector", "instances")

      def self.path
        File.join(DIR, "#{Process.pid}.json")
      end

      def self.write(port:, token:)
        @port = port
        @token = token
        refresh
      end

      def self.refresh
        return unless @port

        model = Sketchup.active_model
        data = { pid: Process.pid, port: @port, token: @token, protocol: PROTOCOL_VERSION,
                 sketchup_version: Sketchup.version,
                 model_title: model&.title, model_path: model&.path }
        FileUtils.mkdir_p(DIR)
        File.write(path, JSON.generate(data))
      end

      def self.remove
        File.delete(path) if File.exist?(path)
      end

      class AppObserver < Sketchup::AppObserver
        def onQuit
          Registry.remove
        end

        def onNewModel(model)
          watch(model)
        end

        def onOpenModel(model)
          watch(model)
        end

        def watch(model)
          model.add_observer(ModelObserver.new)
          Registry.refresh
        end
      end

      class ModelObserver < Sketchup::ModelObserver
        def onSaveModel(_model)
          Registry.refresh
        end
      end
    end
  end
end
