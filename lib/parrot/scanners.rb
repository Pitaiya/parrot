# frozen_string_literal: true

require_relative "error"

module Parrot
  # Registry of scanners, discovered by file convention.
  #
  # A scanner gem ships `parrot/scanners/<id>.rb` defining a module under
  # `Parrot::Scanners` with an `ID` constant and a `call(context)` method.
  # Parrot finds those files in the installed gems and the load path. It
  # never needs to know a scanner by name.
  module Scanners
    GLOB = "parrot/scanners/*.rb"

    # What a scanner receives: the repository root, the `debt_analyzer`
    # section (nil when absent) and today's date in UTC.
    Context = Struct.new(:root, :config, :today, keyword_init: true)

    class << self
      def all
        @all ||= discover
      end

      def fetch(id)
        all.fetch(id) do
          available = all.keys.sort.join(", ")
          raise ScannerError, "unknown scanner '#{id}' (available: #{available.empty? ? "none" : available})"
        end
      end

      def reset!
        @all = nil
      end

      private

      def discover
        Gem.find_files(GLOB).each { |file| require file }
        constants.each_with_object({}) do |name, registry|
          mod = const_get(name)
          next unless scanner?(mod)

          raise ScannerError, "duplicate scanner id '#{mod::ID}'" if registry.key?(mod::ID)

          registry[mod::ID] = mod
        end
      end

      def scanner?(mod)
        mod.is_a?(Module) && mod.const_defined?(:ID, false) && mod.respond_to?(:call)
      end
    end
  end
end
