# frozen_string_literal: true

module Parrot
  class Error < StandardError; end
  class ConfigError < Error; end
  class ScannerError < Error; end
end
