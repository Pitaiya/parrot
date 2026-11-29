# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "error"

module Parrot
  class BaselineError < Error; end

  # Checks out a commit of the repository in a temporary Git worktree, so the
  # same scanner can run on the base of a pull request.
  class Baseline
    def initialize(root, commit)
      @root = root
      @commit = commit
    end

    def with_checkout
      Dir.mktmpdir("parrot-base") do |dir|
        target = File.join(dir, "checkout")
        add_worktree(target)
        begin
          yield target
        ensure
          remove_worktree(target)
        end
      end
    end

    private

    def add_worktree(target)
      _out, err, status = Open3.capture3("git", "worktree", "add", "--detach", "--quiet", target, @commit,
                                         chdir: @root)
      return if status.success?

      raise BaselineError, "base commit #{@commit} is not available (#{err.strip}); fetch full history to compare"
    rescue SystemCallError => e
      raise BaselineError, "cannot run git: #{e.message}"
    end

    def remove_worktree(target)
      Open3.capture3("git", "worktree", "remove", "--force", target, chdir: @root)
    rescue SystemCallError
      nil
    end
  end
end
