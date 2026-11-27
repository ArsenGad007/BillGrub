class PagesController < ApplicationController
  before_action :authenticate_user!, only: %i[likes history]

  # По 20 карточек на страницу списка — как в одной выборке API Госдумы.
  BILLS_PER_PAGE = 20

  # Главная: список законопроектов из базы + поиск + фильтр по дате внесения.
  def home
    @query = params[:q].to_s.strip
    @from = parse_date(params[:from])
    @to = parse_date(params[:to])

    scope = Bill.search(@query)
    scope = scope.where("registered_on >= ?", @from) if @from
    scope = scope.where("registered_on <= ?", @to) if @to
    @total_pages = [ (scope.count / BILLS_PER_PAGE.to_f).ceil, 1 ].max
    @page = params[:page].to_i.clamp(1, @total_pages)
    @bills = scope.recent.offset((@page - 1) * BILLS_PER_PAGE).limit(BILLS_PER_PAGE)
  end

  # Закладки текущего пользователя, свежие сверху.
  def likes
    @bills = Bill.joins(:bookmarks)
                 .where(bookmarks: { user_id: current_user.id })
                 .order("bookmarks.created_at DESC")
  end

  # Ранее просмотренные законопроекты.
  def history
    @bills = current_user.recent_bills
  end

  private

  # Строку даты из формы в Date; мусор -> nil (без фильтра).
  def parse_date(value)
    Date.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end
end
