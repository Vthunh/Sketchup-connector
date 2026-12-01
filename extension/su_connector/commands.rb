require "tmpdir"
require File.join(__dir__, "version")

module VThunh
  module SUConnector
    class CommandError < StandardError
      attr_reader :code

      def initialize(code, message)
        super(message)
        @code = code
      end
    end

    # Mỗi lệnh: (args Hash khoá chuỗi, từ JSON) → Hash. Không biết gì về socket, để test
    # gọi thẳng được.
    module Commands
      NAMES = %w[hello get_model_info get_selection screenshot eval_ruby].freeze
      DEFAULT_LIMIT = 50
      MAX_RESULT = 20_000
      MAX_WIDTH = 2048
      UNITS = %w[in ft mm cm m yd].freeze

      def self.call(name, args)
        raise CommandError.new("UNKNOWN_CMD", "Lệnh không tồn tại: #{name}") unless NAMES.include?(name)

        send(name, args || {})
      end

      def self.hello(_args)
        { protocol: PROTOCOL_VERSION, sketchup: Sketchup.version, ruby: RUBY_VERSION,
          extension: VERSION, commands: NAMES }
      end

      def self.get_model_info(args)
        model = Sketchup.active_model
        n = limit(args)
        counts = Hash.new(0)
        model.entities.each { |e| counts[type_name(e)] += 1 }
        components = model.definitions.reject { |d| d.group? || d.image? }.map(&:name)
        {
          title: model.title, path: model.path, saved: !model.modified?,
          units: UNITS[model.options["UnitsOptions"]["LengthUnit"]],
          bounds: size(model.bounds), counts: counts,
          components: list(components, n),
          tags: list(model.layers.map(&:name), n),
          materials: list(model.materials.map(&:name), n),
          scenes: list(model.pages.map(&:name), n)
        }
      end

      def self.get_selection(args)
        selected = Sketchup.active_model.selection.to_a
        { total: selected.size, items: selected.first(limit(args)).map { |e| entity_hash(e) } }
      end

      def self.screenshot(args)
        width = (args["width"] || 1024).to_i.clamp(1, MAX_WIDTH)
        view = Sketchup.active_model.active_view
        height = (width * view.vpheight.to_f / view.vpwidth).round
        path = File.join(Dir.tmpdir, "su_connector_#{Process.pid}_#{rand(1_000_000_000)}.png")
        ok = view.write_image(filename: path, width: width, height: height, antialias: true)
        raise CommandError.new("SCREENSHOT_FAILED", "view.write_image không ghi được #{path}") unless ok && File.exist?(path)

        { path: path, width: width, height: height }
      end

      # Gói trong một operation: một Ctrl+Z hoàn tác trọn; lỗi giữa chừng thì model trở về như trước.
      # args["step"] (C03): lệnh cùng step với lệnh Claude ngay trước nối vào nó (transparent)
      # → một Ctrl+Z bỏ trọn bước. Lỗi khi đang nối thì abort huỷ cả bước (API không huỷ riêng được).
      def self.eval_ruby(args)
        model = Sketchup.active_model
        step = args["step"]&.to_s
        chain = !step.nil? && chain?(model, step)
        model.start_operation(step ? "Claude: #{step}" : "Claude: eval_ruby", true, false, chain)
        begin
          result = eval(args["code"].to_s, TOPLEVEL_BINDING, "eval_ruby") # rubocop:disable Security/Eval
        rescue StandardError, ScriptError => e
          model.abort_operation
          msg = "#{e.class}: #{e.message}"
          msg += "\nĐã hoàn tác cả bước `#{step}` (#{@step[:count] + 1} lệnh): làm lại bước từ đầu." if chain
          @step = nil if step
          trace = (e.backtrace || []).first(10).join("\n")
          raise CommandError.new("RUBY_ERROR", "#{msg}\n#{trace}")
        end
        model.commit_operation
        return { result: truncate(result.inspect) } unless step

        count = chain ? @step[:count] + 1 : 1
        @step = { model: model, name: step, sig: watcher(model).sig, count: count }
        { result: truncate(result.inspect), step: step, noi_vao_buoc: chain, so_lenh_trong_buoc: count }
      end

      # Đếm mọi commit / undo / redo trên model. Chữ ký đổi từ sau lệnh Claude trước = có thao
      # tác khác chen vào (của chủ) → không nối, nếu không transparent sẽ gộp vào thao tác đó.
      class UndoWatcher < Sketchup::ModelObserver
        attr_reader :sig

        def initialize
          super
          @sig = 0
        end

        def onTransactionCommit(_model)
          @sig += 1
        end

        def onTransactionUndo(_model)
          @sig += 1
        end

        def onTransactionRedo(_model)
          @sig += 1
        end
      end

      # Gắn lười, một watcher mỗi model (đổi file thì model mới, bước cũ tự hết khớp).
      def self.watcher(model)
        (@watchers ||= {})[model] ||= UndoWatcher.new.tap { |w| model.add_observer(w) }
      end

      def self.chain?(model, step)
        s = @step
        !s.nil? && s[:model] == model && s[:name] == step && s[:sig] == watcher(model).sig
      end

      def self.entity_hash(entity)
        h = { type: type_name(entity), persistent_id: entity.persistent_id }
        h[:name] = entity.name if entity.respond_to?(:name)
        if entity.respond_to?(:definition)
          h[:definition] = entity.definition.name
          h[:children] = entity.definition.entities.size
        end
        h[:tag] = entity.layer.name if entity.respond_to?(:layer)
        h[:material] = entity.material&.name if entity.respond_to?(:material)
        h[:size] = size(entity.bounds) if entity.respond_to?(:bounds)
        h
      end

      def self.type_name(entity)
        entity.class.name.split("::").last
      end

      def self.size(bounds)
        [bounds.width, bounds.height, bounds.depth].map { |v| Sketchup.format_length(v) }
      end

      def self.limit(args)
        n = (args["limit"] || DEFAULT_LIMIT).to_i
        n.positive? ? n : DEFAULT_LIMIT
      end

      def self.list(names, limit)
        { total: names.size, items: names.first(limit) }
      end

      def self.truncate(text)
        return text if text.size <= MAX_RESULT

        "#{text[0, MAX_RESULT]}… (đã cắt, tổng #{text.size} ký tự)"
      end
    end
  end
end
