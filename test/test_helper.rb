ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end

class ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
end

# Простейшая заглушка метода на время блока: Minitest::Mock недоступен в
# bundled-поставке Minitest 6 (файл minitest/mock отсутствует).
def with_stub(object, method, implementation)
  original = object.method(method)
  object.define_singleton_method(method, implementation)
  yield
ensure
  object.define_singleton_method(method, original)
end

# Сеть в тестах не используется. Полный текст грузится контроллером на show
# через DumaApi::FullTextLoader — по умолчанию подменяем его бездействующим
# экземпляром; тестам самого загрузчика доступен настоящий класс: достаточно
# передать http_get_page/http_get_document в DumaApi::FullTextLoader.new.
FULL_TEXT_LOADER_NEW = DumaApi::FullTextLoader.method(:new)
NULL_FULL_TEXT_LOADER = Class.new do
  def initialize(_bill); end

  def load!
    false
  end
end

DumaApi::FullTextLoader.define_singleton_method(:new) do |bill, **options|
  if options[:http_get_page].nil? && options[:http_get_document].nil?
    NULL_FULL_TEXT_LOADER.new(bill)
  else
    FULL_TEXT_LOADER_NEW.call(bill, **options)
  end
end
