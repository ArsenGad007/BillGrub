# Скачивает документ законопроекта и извлекает из него текст.
#
# API Госдумы отдаёт документы в RTF и PDF (ссылки вида
# https://sozd.duma.gov.ru/download/...). Текст извлекается из TXT и RTF
# (см. DumaApi::RtfText) и из PDF (см. DumaApi::PdfText — чистый Ruby,
# без внешних зависимостей).

# Zeitwerk не загружает стандартную библиотеку Ruby — подключаем явно.
require "net/http"
require "uri"

module DumaApi
  class DocumentFetcher
    OPEN_TIMEOUT = 5
    READ_TIMEOUT = 30
    MAX_BYTES = 8.megabytes

    def initialize(http_get: nil)
      @http_get = http_get
    end

    # Возвращает текст документа или nil, если формат не поддерживается.
    # Ссылки sozd.duma.gov.ru/download/<GUID> обычно без расширения — это RTF;
    # расширения нет, но байты начинаются с %PDF- — значит это PDF.
    def fetch(url)
      return nil if url.blank?

      body = downloaded_body(url).to_s
      if url.downcase.end_with?(".pdf") || body.start_with?("%PDF-")
        return PdfText.extract(body)
      end

      case url.downcase
      when /\.txt\z/
        RtfText.cleanup(body)
      else
        RtfText.extract(body).presence
      end
    end

    private

    def downloaded_body(url)
      uri = URI.parse(url)
      result = @http_get ? @http_get.call(uri) : perform_http(uri)
      result[:status] == 200 ? result[:body].to_s : ""
    rescue URI::InvalidURIError
      ""
    end

    def perform_http(uri)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
        open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.get("#{uri.path}#{uri.query ? "?#{uri.query}" : ''}")
      end
      { status: response.code.to_i, body: response.body.byteslice(0, MAX_BYTES).to_s }
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED
      { status: 0, body: "" }
    end
  end
end
