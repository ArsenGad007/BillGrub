require "test_helper"

# Пагинация главной страницы: 20 карточек на страницу, «Назад»/«Вперёд»,
# номера страниц, мусорные значения page, поиск сохраняется в ссылках.
class BillsPaginationTest < ActionDispatch::IntegrationTest
  # 25 свежих законопроектов поверх фикстурных (все даты позже фикстурных)
  # -> 2 страницы: 20 карточек + остаток.
  setup do
    25.times do |i|
      Bill.create!(number: "№ 9000#{format("%02d", i)}-8",
                   title: "Законопроект о пагинации №#{i}",
                   status: "under_review",
                   registered_on: Date.current - i,
                   source_url: "https://sozd.duma.gov.ru/bill/9000#{format("%02d", i)}")
    end
  end

  test "список разбивается по 20: первая страница и панель пагинации" do
    get root_path
    assert_response :success

    assert_equal 20, css_select("article.bill").size
    assert_select "nav.pagination"
    # Текущая — 1, «Назад» неактивна, «Вперёд» ведёт на вторую страницу
    assert_select "span.pagination__page--current", text: "1"
    assert_select "span.pagination__nav--disabled", text: /Назад/
    assert_select "a[rel=next][href*='page=2']"
  end

  test "вторая страница показывает остаток, «Вперёд» становится неактивной" do
    get root_path, params: { page: 2 }
    assert_response :success

    assert_equal Bill.count - 20, css_select("article.bill").size
    assert_select "a[rel=prev][href*='page=1']"
    assert_select "span.pagination__nav--disabled", text: /Вперёд/
    assert_select "span.pagination__page--current", text: "2"
    # Самая свежая карточка осталась на первой странице, «хвост» — здесь
    assert_select "article.bill .number", text: /№ 900000-8/, count: 0
    assert_select "article.bill .number", text: /№ 900024-8/
  end

  test "страница за пределами диапазона и мусорное значение зажимаются" do
    get root_path, params: { page: 999 }
    assert_response :success
    assert_equal Bill.count - 20, css_select("article.bill").size
    assert_select "span.pagination__page--current", text: "2"

    get root_path, params: { page: "мусор" }
    assert_response :success
    assert_equal 20, css_select("article.bill").size
    assert_select "span.pagination__page--current", text: "1"
  end

  test "при поиске и переходе по страницам поисковый запрос сохраняется" do
    # Запрос целиком строчный: SQLite LOWER() не трогает кириллицу,
    # поэтому регистрозависимые запросы к заглавным названиям — отдельная тема.
    get root_path, params: { q: "пагинации" }
    assert_response :success
    assert_equal 20, css_select("article.bill").size

    # Ссылка «Вперёд» несёт и страницу, и поисковый запрос
    next_href = css_select("a[rel=next]").first["href"]
    assert_includes next_href, "page=2"
    assert_includes CGI.unescape(next_href), "пагинации"

    get root_path, params: { q: "пагинации", page: 2 }
    assert_equal 5, css_select("article.bill").size
  end
end
