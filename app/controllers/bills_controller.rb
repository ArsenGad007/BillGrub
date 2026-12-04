class BillsController < ApplicationController
  before_action :authenticate_user!, only: :sync

  # Карточка законопроекта + запись просмотра в историю.
  def show
    @bill = Bill.find(params[:id])

    # Полный текст грузится лениво при первом открытии карточки: поиск API
    # ссылку на документ не отдаёт, её достаём с публичной страницы sozd.
    # Сбой сети страницу не ломает — загрузчик ошибки глотает.
    DumaApi::FullTextLoader.new(@bill).load! if @bill.full_text.blank?

    ViewHistory.record!(user: current_user, bill: @bill) if user_signed_in?
  end

  # Кнопка «Загрузить из Госдумы»: импорт свежих законопроектов в базу.
  def sync
    unless ApiKeys.duma_configured?
      return redirect_to root_path,
        alert: "API Госдумы не настроен: заполните в config/api_keys.yml личный ключ duma.key и ключ приложения duma.app_token (см. config/api_keys.example.yml)"
    end

    # Догрузка: каждый клик добавляет до 500 законопроектов старее всех
    # загруженных (первый клик при пустой базе — самые свежие 500).
    stats = DumaApi::Importer.new.import!(to: Bill.minimum(:registered_on))
    redirect_to root_path, notice: "Госдума: #{stats.summary}"
  rescue DumaApi::Error => e
    redirect_to root_path, alert: "Ошибка обращения к API Госдумы: #{e.message}"
  end
end
