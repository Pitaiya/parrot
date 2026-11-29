# frozen_string_literal: true

require "yaml"
require_relative "error"

module Parrot
  # Finds and reads the `scanners` configuration of a repository.
  #
  # Two places are accepted: a `.parrot` file (the default) and a `scanners`
  # key inside `service.yaml`. When both define it, `.parrot` wins and a
  # warning is reported. There is no merge. The section maps a scanner id to
  # that scanner's own settings; listing a scanner without settings enables it
  # with defaults:
  #
  #   scanners:
  #     debt:
  #       checks: [{ type: overdue-debt }]
  #     critic:
  module Config
    PARROT_FILE = ".parrot"
    SERVICE_FILE = "service.yaml"
    SECTION = "scanners"

    # `scanners` is a Hash of scanner id => settings (a Hash or nil), or nil
    # when no file defines the section.
    Result = Struct.new(:source, :path, :scanners, :warnings) do
      # The ids the configuration asks to run, or nil when it does not choose.
      def scanner_ids
        scanners&.keys
      end

      # The settings of one scanner, or nil when none were written.
      def settings_for(id)
        scanners&.fetch(id, nil)
      end
    end

    # Reads a YAML mapping safely: no aliases and no arbitrary classes.
    def self.read_mapping(path)
      data = YAML.safe_load_file(path, permitted_classes: [], aliases: false)
      return {} if data.nil?
      raise ConfigError, "#{path}: top level must be a mapping" unless data.is_a?(Hash)

      data
    rescue Psych::Exception => e
      raise ConfigError, "#{path}: invalid YAML (#{e.message})"
    end

    class Loader
      def initialize(root)
        @root = root
      end

      def load
        parrot_file = read_section(PARROT_FILE)
        service = read_section(SERVICE_FILE)

        return none_result if parrot_file.nil? && service.nil?

        warnings = []
        warnings << both_defined_warning if parrot_file && service
        chosen = parrot_file || service
        Result.new(chosen[:source], chosen[:path], chosen[:section], warnings)
      end

      private

      def none_result
        Result.new(:none, nil, nil, ["no #{SECTION} configuration found; every installed scanner will run"])
      end

      def both_defined_warning
        "#{SECTION} found in both #{PARROT_FILE} and #{SERVICE_FILE}; using #{PARROT_FILE}"
      end

      def read_section(file_name)
        path = File.join(@root, file_name)
        return nil unless File.file?(path)

        section = Config.read_mapping(path)[SECTION]
        return nil if section.nil?

        validate!(section, path)
        { source: file_name, path: path, section: section }
      end

      def validate!(section, path)
        raise ConfigError, "#{path}: #{SECTION} must be a mapping of scanner id to settings" unless section.is_a?(Hash)

        section.each do |id, settings|
          next if id.is_a?(String) && (settings.nil? || settings.is_a?(Hash))

          raise ConfigError, "#{path}: #{SECTION}.#{id} must be a mapping or empty"
        end
      end
    end
  end
end
