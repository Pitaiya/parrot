# frozen_string_literal: true

require_relative "config"
require_relative "error"
require_relative "scanners"

module Parrot
  # Writes a starting `.parrot` file listing the scanners to run. Nothing
  # else in the repository is touched.
  class Init
    Result = Struct.new(:path, :scanner_ids, :warnings)

    HEADER = <<~YAML
      # Scanners that parrot runs on this repository.
      # Each key is a scanner id and its settings go under it. A scanner listed
      # without settings runs with its defaults.
    YAML

    def initialize(root)
      @root = root
    end

    # `ids` empty means every installed scanner. An existing `.parrot` is only
    # replaced with `force`.
    def call(ids: [], force: false)
      path = File.join(@root, Config::PARROT_FILE)
      raise ConfigError, "#{path} already exists; use --force to replace it" if File.exist?(path) && !force

      chosen = select(ids)
      File.binwrite(path, render(chosen))
      Result.new(path, chosen, warnings)
    end

    private

    def select(ids)
      ids = Scanners.all.keys.sort if ids.empty?
      raise ScannerError, "no scanner installed; nothing to configure" if ids.empty?

      ids.uniq.each { |id| Scanners.fetch(id) }
    end

    def render(ids)
      "#{HEADER}#{Config::SECTION}:\n#{ids.map { |id| "  #{id}:\n" }.join}"
    end

    def warnings
      service = File.join(@root, Config::SERVICE_FILE)
      return [] unless File.file?(service) && Config.read_mapping(service).key?(Config::SECTION)

      ["#{Config::SERVICE_FILE} also defines #{Config::SECTION}; #{Config::PARROT_FILE} takes precedence"]
    end
  end
end
