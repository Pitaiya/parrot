# frozen_string_literal: true

require "thor"

module Parrot
  class Scan < Thor
    def self.exit_on_failure?
      true
    end

    desc "debt", "Scan a repository for technical debt (not implemented yet)"
    def debt
      raise Thor::Error, "scan debt is not implemented yet"
    end

    desc "critic", "Infer service criticality from static signals (not implemented yet)"
    def critic
      raise Thor::Error, "scan critic is not implemented yet"
    end
  end

  class CLI < Thor
    def self.exit_on_failure?
      true
    end

    desc "version", "Print the parrot version"
    def version
      puts Parrot::VERSION
    end

    desc "validate [PATH]", "Find the debt_analyzer configuration of the repository at PATH (default: .)"
    def validate(path = ".")
      result = Config::Loader.new(path).load
      result.warnings.each { |warning| warn "warning: #{warning}" }
      puts "configuration: #{result.source}"
    rescue ConfigError => e
      raise Thor::Error, e.message
    end

    desc "scan SUBCOMMAND", "Run a scanner"
    subcommand "scan", Scan
  end
end
