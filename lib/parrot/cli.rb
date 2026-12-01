# frozen_string_literal: true

require "json"
require "thor"
require_relative "config"
require_relative "error"
require_relative "init"
require_relative "runner"
require_relative "scanners"
require_relative "version"

module Parrot
  class CLI < Thor
    def self.exit_on_failure?
      true
    end

    desc "version", "Print the parrot version"
    def version
      puts Parrot::VERSION
    end

    desc "validate [PATH]", "Find the scanners configuration of the repository at PATH (default: .)"
    def validate(path = ".")
      result = Config::Loader.new(path).load
      result.warnings.each { |warning| warn "warning: #{warning}" }
      puts "configuration: #{result.source}"
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc "init [PATH]", "Write a starting .parrot file at PATH (default: .)"
    method_option :only, type: :array, desc: "Scanners to list (default: all installed)"
    method_option :force, type: :boolean, desc: "Replace an existing .parrot file"
    def init(path = ".")
      raise Thor::Error, "#{path} is not a directory" unless File.directory?(path)

      result = Init.new(path).call(ids: options[:only] || [], force: options[:force])
      result.warnings.each { |warning| warn "warning: #{warning}" }
      puts "wrote #{Config::PARROT_FILE} with: #{result.scanner_ids.join(", ")}"
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc "scanners", "List the installed scanners"
    def scanners
      Scanners.all.keys.sort.each { |id| puts id }
    rescue Error => e
      raise Thor::Error, e.message
    end

    desc "scan [PATH]", "Run the selected scanners on the repository at PATH (default: .)"
    method_option :only, type: :array,
                         desc: "Scanners to run (default: those listed under `scanners` in the configuration, " \
                               "or all installed)"
    method_option :output, aliases: "-o", type: :string, desc: "Write the JSON report to a file (default: stdout)"
    method_option :base, type: :string,
                         desc: "Base commit to compare with (default: the base of the pull request, when there is one)"
    def scan(path = ".")
      raise Thor::Error, "#{path} is not a directory" unless File.directory?(path)

      emit(Runner.new(root: path).run(only: options[:only] || [], base: options[:base]))
    rescue Error, JSON::GeneratorError => e
      raise Thor::Error, e.message
    end

    private

    def emit(report)
      report[:warnings].each { |warning| warn "warning: #{warning}" }
      write(JSON.pretty_generate(report) << "\n")
      warn "#{report[:findings].size} finding(s)"
    end

    def write(json)
      if options[:output]
        File.write(options[:output], json)
      else
        print json
      end
    end
  end
end
