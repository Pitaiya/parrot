# frozen_string_literal: true

require_relative "error"

module Parrot
  # Registry of scanners, discovered by file convention.
  #
  # A scanner gem ships `parrot/scanners/<id>.rb` defining a module under
  # `Parrot::Scanners` with an `ID`, an `API_VERSION` and a `call(context)`
  # method. Parrot finds those files in the installed gems and the load path.
  # It never needs to know a scanner by name.
  module Scanners
    GLOB = "parrot/scanners/*.rb"

    # The version of the plugin interface: the `Context` fields and the
    # finding hashes a scanner returns. A scanner declares the version it was
    # written for, and parrot refuses the ones that differ.
    API_VERSION = 1

    # What a scanner receives: the repository root, its tracked files (see
    # Parrot::Files), its own section of the `scanners` configuration (nil
    # when absent) and today's date in UTC.
    Context = Struct.new(:root, :files, :config, :today, keyword_init: true)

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

          ensure_compatible!(mod)
          raise ScannerError, "duplicate scanner id '#{mod::ID}'" if registry.key?(mod::ID)

          registry[mod::ID] = mod
        end
      end

      def scanner?(mod)
        mod.is_a?(Module) && mod.const_defined?(:ID, false) && mod.respond_to?(:call)
      end

      def ensure_compatible!(mod)
        declared = mod.const_defined?(:API_VERSION, false) ? mod::API_VERSION : nil
        return if declared == API_VERSION

        raise ScannerError, "scanner '#{mod::ID}' targets plugin API #{declared.inspect}, " \
                            "but this parrot provides API #{API_VERSION}"
      end
    end
  end
end
