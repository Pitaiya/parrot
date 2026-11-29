# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "error"

module Parrot
  class BaselineError < Error; end

  # Checks out a commit of the repository in a temporary directory, so the same
  # scanners can run on the base of a pull request.
  #
  # The checkout is a separate, throwaway Git repository that only reads the
  # objects of the scanned one. Nothing is added to the client's repository,
  # except when the base commit is missing (a shallow checkout): then it is
  # fetched, which only brings objects and never touches the working tree.
  class Baseline
    def initialize(root, commit)
      @root = File.expand_path(root)
      @commit = commit
    end

    def with_checkout
      fetch_when_missing
      Dir.mktmpdir("parrot-base") do |dir|
        git(dir, "init", "--quiet")
        git(dir, "checkout", "--quiet", "--detach", @commit, env: { "GIT_ALTERNATE_OBJECT_DIRECTORIES" => objects })
        yield dir
      end
    end

    private

    def fetch_when_missing
      return if present?

      _out, err, status = capture(@root, "fetch", "--quiet", "--depth=1", "origin", @commit)
      return if status.success?

      raise BaselineError, "base commit #{@commit} is not available and could not be fetched " \
                           "(#{err.strip}); fetch full history to compare"
    end

    def present?
      _out, _err, status = capture(@root, "cat-file", "-e", "#{@commit}^{commit}")
      status.success?
    end

    def objects
      out, = capture(@root, "rev-parse", "--path-format=absolute", "--git-path", "objects")
      out.strip
    end

    def git(directory, *args, env: {})
      _out, err, status = capture(directory, *args, env: env)
      raise BaselineError, "git #{args.first} failed: #{err.strip}" unless status.success?
    end

    def capture(directory, *, env: {})
      Open3.capture3(env, "git", *, chdir: directory)
    rescue SystemCallError => e
      raise BaselineError, "cannot run git: #{e.message}"
    end
  end
end
