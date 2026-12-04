# Извлечение текста из PDF-документа законопроекта.
#
# sozd.duma.gov.ru отдаёт официальные документы в PDF, когда RTF-версии
# нет (или только пояснительная записка в PDF). Раньше из PDF извлекали
# только ссылку на документ; теперь текст достаём чистой Ruby-библиотекой
# pdf-reader: постранично собираем текстовый слой и чистим разметку.
#
# Сканированные (растровые) PDF текстового слоя не имеют — после
# извлечения текста почти нет. Такой документ бракуем (OCR не делаем):
# упрощать нечего, остаётся ссылка на карточке.

# Zeitwerk не загружает сторонние гемы — подключаем явно.
require "pdf-reader"

module DumaApi
  module PdfText
    # Меньше этого — вероятно, скан без текстового слоя или обложка.
    MIN_CHARS = 50

    module_function

    # Извлекает текст из тела PDF (строка байтов). nil — если это не PDF,
    # файл битый или текстового слоя нет.
    def extract(body)
      return nil if body.blank? || !body.start_with?("%PDF-")

      pages = PDF::Reader.new(StringIO.new(body)).pages.map(&:text)
      text = normalize(pages.join("\n\n"))
      text.length >= MIN_CHARS ? text : nil
    rescue StandardError => e
      Rails.logger&.warn("[DumaApi] PDF не обработан: #{e.class}: #{e.message}")
      nil
    end

    def normalize(text)
      text.gsub("\r\n", "\n")
          .gsub(/[ \t]+/, " ")
          .gsub(/\n{3,}/, "\n\n")
          .strip
    end
  end
end
