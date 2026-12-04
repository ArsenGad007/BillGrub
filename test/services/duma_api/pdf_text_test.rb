require "test_helper"

module DumaApi
  class PdfTextTest < ActiveSupport::TestCase
    FIXTURE = Rails.root.join("test/fixtures/files/sample.pdf").binread

    test "текст извлекается из валидного PDF" do
      text = PdfText.extract(FIXTURE)
      assert_not_nil text
      assert_includes text, "Article 1. This text is used only in automated tests"
      assert_includes text, "Article 3."
      # служебная структура PDF в текст не попадает
      assert_not_includes text, "obj"
      assert_not_includes text, "xref"
    end

    test "пустое тело и не-PDF отбраковываются" do
      assert_nil PdfText.extract(nil)
      assert_nil PdfText.extract("")
      assert_nil PdfText.extract("<html>это не PDF</html>")
    end

    test "битый PDF отбраковывается без исключения" do
      assert_nil PdfText.extract("%PDF-1.4\nбитые данные без объектов")
    end
  end
end
