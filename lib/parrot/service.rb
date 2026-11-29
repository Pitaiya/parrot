# frozen_string_literal: true

require_relative "config"

module Parrot
  # Facts about the scanned service, read from the top level of `service.yaml`.
  Service = Struct.new(:id, :criticality, :dependencies)

  class Service
    CRITICALITIES = %w[low medium high critical].freeze
    DEFAULT_CRITICALITY = "medium"

    def self.load(root)
      path = File.join(root, Config::SERVICE_FILE)
      return new(nil, DEFAULT_CRITICALITY, []) unless File.file?(path)

      data = Config.read_mapping(path)
      new(read_id(data, path), read_criticality(data, path), read_dependencies(data, path))
    end

    def self.read_id(data, path)
      id = data["id"]
      return nil if id.nil?
      raise ConfigError, "#{path}: id must be a string" unless id.is_a?(String)

      id
    end

    def self.read_criticality(data, path)
      value = data.fetch("criticality", DEFAULT_CRITICALITY)
      return value if CRITICALITIES.include?(value)

      raise ConfigError, "#{path}: criticality must be one of #{CRITICALITIES.join(", ")}"
    end

    def self.read_dependencies(data, path)
      value = data.fetch("dependencies", [])
      return value if value.is_a?(Array) && value.all?(String)

      raise ConfigError, "#{path}: dependencies must be a list of strings"
    end

    private_class_method :read_id, :read_criticality, :read_dependencies
  end
end
