# Liệt kê phím tắt đang gán trong SketchUp (Preferences > Shortcuts): phím → lệnh (đường dẫn menu). Ruby API không gán được phím: muốn đổi thì Claude đề xuất, chủ tự gán.
# args: limit (mặc định 200), tim (chỉ dòng có chuỗi này trong phím hoặc lệnh, không phân biệt hoa thường).
# Trả { total:, items: [[phím, lệnh], ...] } sắp theo lệnh.
tim = args["tim"].to_s.downcase
rows = Sketchup.get_shortcuts.map { |s| k, c = s.split("\t", 2); [k.to_s, c.to_s] }
rows = rows.select { |k, c| "#{k}\t#{c}".downcase.include?(tim) }
limit = args["limit"].to_i.positive? ? args["limit"].to_i : 200
{ total: rows.size, items: rows.sort_by { |k, c| [c, k] }.first(limit) }
