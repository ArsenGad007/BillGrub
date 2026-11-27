# Вспомогательные методы для страниц PagesController.
module PagesHelper
  # Номера страниц для панели пагинации: скользящее окно ±2 вокруг текущей
  # страницы, первая и последняя всегда видны, в разрывах — «…».
  # Пример: current=5, total=20 -> [1, "…", 3, 4, 5, 6, 7, "…", 20].
  def pagination_pages(current, total)
    pages = ([current - 2, 1].max..[current + 2, total].min).to_a
    pages.unshift(1) unless pages.include?(1)
    pages.push(total) unless pages.include?(total)

    pages.each_with_index.flat_map do |item, index|
      gap = index.positive? && item - pages[index - 1] > 1
      gap ? ["…", item] : [item]
    end
  end
end
