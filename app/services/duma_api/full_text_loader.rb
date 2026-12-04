# Ленивая загрузка полного текста законопроекта при открытии карточки.
#
# Поиск API Госдумы ссылку на документ не отдаёт (lastEvent.document содержит
# только имя и тип), поэтому при импорте текста нет. Ссылки лежат на публичной
# странице законопроекта sozd.duma.gov.ru/bill/<номер>: из HTML достаём адрес
# /download/<GUID> (обычно это RTF), скачиваем и извлекаем текст
# (DocumentFetcher + RtfText). Результат сохраняется в базе — на карточке текст
# появляется после первого открытия, повторные открытия в сеть не ходят.

# Zeitwerk не загружает стандартную библиотеку Ruby — подключаем явно.
require "net/http"
require "uri"
require "cgi"

module DumaApi
  class FullTextLoader
    # Ссылки на документы в HTML страницы sozd.duma.gov.ru.
    DOWNLOAD_PATTERN = %r{/download/[^\s"'<>\\]+}i

    OPEN_TIMEOUT = 5
    READ_TIMEOUT = 15

    def initialize(bill, http_get_page: nil, http_get_document: nil)
      @bill = bill
      @http_get_page = http_get_page
      @http_get_document = http_get_document
      @fetcher = DocumentFetcher.new(http_get: http_get_document)
    end

    # true — карточка обновилась (появился текст или ссылка на документ).
    def load!
      return false if @bill.full_text.present?

      url = @bill.document_url.presence || document_url_from_page
      return false if url.blank?

      text = @fetcher.fetch(url)
      attrs = { document_url: url }
      if text.present?
        attrs[:full_text] = text
        attrs[:original_text] = @bill.original_text.presence || text
      end
      @bill.update!(attrs)
      true
    rescue StandardError => e
      Rails.logger.warn("[DumaApi] Полный текст #{@bill.number} не загрузился: #{e.class}: #{e.message}")
      false
    end

    private

    # Первая не-PDF ссылка на документ (текст из RTF/TXT чище, чем из PDF);
    # если ссылок без PDF нет — берём PDF: текст извлечём через PdfText.
    def document_url_from_page
      page = fetch_page(@bill.source_url)
      return nil if page.blank?

      links = page.scan(DOWNLOAD_PATTERN).map { |link| CGI.unescapeHTML(link) }.uniq
      picked = links.find { |link| !link.downcase.end_with?(".pdf") } || links.first
      picked && absolute(picked)
    end

    def fetch_page(url)
      uri = URI.parse(url.to_s)
      result = @http_get_page ? @http_get_page.call(uri) : perform_http(uri)
      result[:status] == 200 ? result[:body].to_s : ""
    rescue URI::InvalidURIError
      ""
    end

    def perform_http(uri)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
        open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.get("#{uri.path}#{uri.query ? "?#{uri.query}" : ''}",
          "User-Agent" => "Mozilla/5.0 (X11; Linux x86_64) BillGrub/1.0 (учебный проект)")
      end
      { status: response.code.to_i, body: response.body }
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED
      { status: 0, body: "" }
    end

    def absolute(link)
      link.start_with?("http") ? link : "https://sozd.duma.gov.ru#{link}"
    end
  end
end
