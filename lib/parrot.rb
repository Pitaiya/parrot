# frozen_string_literal: true

require_relative "parrot/version"
require_relative "parrot/config"
require_relative "parrot/cli"

module Parrot
  class Error < StandardError; end
end
