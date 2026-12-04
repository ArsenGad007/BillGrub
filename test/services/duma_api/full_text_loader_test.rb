require "test_helper"

module DumaApi
  class FullTextLoaderTest < ActiveSupport::TestCase
    # Страница sozd.duma.gov.ru: PDF-пояснительная записка + RTF-законопроект.
    PAGE_HTML = <<~HTML
      <html><body>
        <a href="/download/ABC-PDF.pdf">Пояснительная записка (PDF)</a>
        <a href="/download/4B2F9C8D-11">Законопроект (RTF)</a>
      </body></html>
    HTML
    # RTF: «Статья» закодирована байтами CP1251 (\'hh), остальное — plain text.
    RTF = "{\\rtf1\\ansi \\'d1\\'f2\\'e0\\'f2\\'fc\\'ff 1. Общие положения.\\par Статья 2.}".freeze
    # Настоящий одностраничный PDF (генерируется scripts/make_test_pdf.rb).
    SAMPLE_PDF = Rails.root.join("test/fixtures/files/sample.pdf").binread

    def loader(bill, page: { status: 200, body: PAGE_HTML }, document: { status: 200, body: RTF })
      DumaApi::FullTextLoader.new(bill,
        http_get_page: ->(_uri) { page },
        http_get_document: ->(_uri) { document })
    end

    def imported_bill
      Bill.create!(number: "№ 999001-8", title: "Тест полного текста",
        status: :under_review, registered_on: Date.current,
        source_url: "https://sozd.duma.gov.ru/bill/999001-8")
    end

    test "текст документа скачивается со страницы sozd и попадает в карточку" do
      bill = imported_bill

      assert loader(bill).load!

      # Приоритет у RTF-ссылки: текст из неё чище, чем из PDF
      assert_equal "https://sozd.duma.gov.ru/download/4B2F9C8D-11", bill.reload.document_url
      assert bill.full_text.include?("Статья 1")
      assert_equal bill.full_text, bill.original_text
    end

    test "если документ только в PDF — текст извлекается из PDF" do
      bill = imported_bill
      page = { status: 200, body: '<a href="/download/ONLY-PDF.pdf">документ</a>' }

      assert loader(bill, page: page, document: { status: 200, body: SAMPLE_PDF }).load!

      assert_equal "https://sozd.duma.gov.ru/download/ONLY-PDF.pdf", bill.reload.document_url
      assert bill.full_text.include?("Article 1")
      assert_equal bill.full_text, bill.original_text
    end

    test "PDF недоступен — сохраняется ссылка без текста" do
      bill = imported_bill
      page = { status: 200, body: '<a href="/download/ONLY-PDF.pdf">документ</a>' }

      assert loader(bill, page: page, document: { status: 503, body: "" }).load!

      assert_equal "https://sozd.duma.gov.ru/download/ONLY-PDF.pdf", bill.reload.document_url
      assert_nil bill.reload.full_text
    end

    test "страница недоступна — карточка не ломается, текст не появляется" do
      bill = imported_bill
      page = { status: 503, body: "" }

      assert_not loader(bill, page: page).load!

      assert_nil bill.reload.document_url
      assert_nil bill.full_text
    end

    test "повторная загрузка при наличии текста в сеть не ходит" do
      bill = imported_bill
      bill.update!(full_text: "уже загружен")

      called = false
      spy = lambda { called = true; { status: 200, body: PAGE_HTML } }
      result = DumaApi::FullTextLoader.new(bill, http_get_page: spy, http_get_document: spy).load!

      assert_not result
      assert_not called
    end
  end
end
