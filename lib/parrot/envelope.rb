# frozen_string_literal: true

require "json"
require "open3"

module Parrot
  # Facts about where the scan ran, taken from the GitHub Actions environment
  # and from Git. Outside GitHub Actions, only the commit (when the directory
  # is a Git checkout) is known.
  module Envelope
    def self.build(root, env = ENV)
      event = read_event(env["GITHUB_EVENT_PATH"])
      pull = event["pull_request"]

      {
        repo: env["GITHUB_REPOSITORY"],
        commit: commit(root, env, pull),
        ref: env["GITHUB_REF"],
        is_default_branch: default_branch_state(env, event, pull),
        pull_request: pull && pull["number"],
        base_commit: pull&.dig("base", "sha")
      }
    end

    def self.commit(root, env, pull)
      pull&.dig("head", "sha") || env["GITHUB_SHA"] || git_head(root)
    end

    # nil when unknown, false for pull requests, true or false for branch runs.
    def self.default_branch_state(env, event, pull)
      return false if pull
      return nil unless env["GITHUB_REF_TYPE"] == "branch"

      default = event.dig("repository", "default_branch")
      default.nil? ? nil : default == env["GITHUB_REF_NAME"]
    end

    def self.read_event(path)
      return {} unless path && File.file?(path)

      data = JSON.parse(File.read(path))
      data.is_a?(Hash) ? data : {}
    rescue JSON::ParserError
      {}
    end

    def self.git_head(root)
      out, _err, status = Open3.capture3("git", "rev-parse", "HEAD", chdir: root)
      status.success? ? out.strip : nil
    rescue SystemCallError
      nil
    end

    private_class_method :commit, :default_branch_state, :read_event, :git_head
  end
end
