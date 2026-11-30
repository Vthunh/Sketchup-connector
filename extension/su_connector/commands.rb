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
      def self.eval_ruby(args)
        model = Sketchup.active_model
        model.start_operation("Claude: eval_ruby", true)
        begin
          result = eval(args["code"].to_s, TOPLEVEL_BINDING, "eval_ruby") # rubocop:disable Security/Eval
        rescue StandardError, ScriptError => e
          model.abort_operation
          trace = (e.backtrace || []).first(10).join("\n")
          raise CommandError.new("RUBY_ERROR", "#{e.class}: #{e.message}\n#{trace}")
        end
        model.commit_operation
        { result: truncate(result.inspect) }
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
