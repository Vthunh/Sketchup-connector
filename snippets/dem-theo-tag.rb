# Đếm Group/ComponentInstance theo tag trên toàn model, kể cả lồng trong group/component, theo số lần xuất hiện thật (ghế trong bàn đặt 4 lần = 4).
# args: limit (số tag trả về, mặc định 50). Tag là tag riêng của từng instance, không tính tag của group cha.
# Trả { total_tags:, items: [[tag, số lượng], ...] } sắp giảm dần.
occurrences = {}
count_of = lambda do |parent|
  next 1 if parent.is_a?(Sketchup::Model)

  occurrences[parent] ||= parent.instances.sum { |i| count_of.call(i.parent) }
end
counts = Hash.new(0)
Sketchup.active_model.definitions.each do |d|
  next if d.image?

  d.instances.each { |i| counts[i.layer.name] += count_of.call(i.parent) }
end
limit = args["limit"].to_i.positive? ? args["limit"].to_i : 50
items = counts.select { |_, n| n.positive? }.sort_by { |name, n| [-n, name] }
{ total_tags: items.size, items: items.first(limit) }
