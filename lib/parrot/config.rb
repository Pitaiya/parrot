# frozen_string_literal: true

require "yaml"

module Parrot
  class ConfigError < StandardError; end

  # Finds and reads the `debt_analyzer` configuration of a repository.
  #
  # Two places are accepted: a `.parrot` file (the default) and a
  # `debt_analyzer` key inside `service.yaml`. When both define it,
  # `.parrot` wins and a warning is reported. There is no merge.
  module Config
    PARROT_FILE = ".parrot"
    SERVICE_FILE = "service.yaml"
    SECTION = "debt_analyzer"

    Result = Struct.new(:source, :path, :debt_analyzer, :warnings)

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
        Result.new(:none, nil, nil, ["no #{SECTION} configuration found; defaults will be used"])
      end

      def both_defined_warning
        "#{SECTION} found in both #{PARROT_FILE} and #{SERVICE_FILE}; using #{PARROT_FILE}"
      end

      def read_section(file_name)
        path = File.join(@root, file_name)
        return nil unless File.file?(path)

        data = parse(path)
        section = data[SECTION]
        return nil if section.nil?

        { source: file_name, path: path, section: section }
      end

      def parse(path)
        data = YAML.safe_load_file(path, permitted_classes: [], aliases: false)
        return {} if data.nil?
        raise ConfigError, "#{path}: top level must be a mapping" unless data.is_a?(Hash)

        data
      rescue Psych::Exception => e
        raise ConfigError, "#{path}: invalid YAML (#{e.message})"
      end
    end
  end
end
