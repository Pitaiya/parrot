# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
# Simulates an installed scanner gem that ships parrot/scanners/fake.rb.
$LOAD_PATH.unshift(File.expand_path("fixtures/scanners", __dir__))

require "minitest/autorun"
require "open3"
require "tmpdir"
require "json"
require "parrot"

# Helpers to build throwaway Git repositories. The identity below only exists
# inside the temporary repositories the tests create.
module GitHelper
  def git(dir, *args)
    command = ["git", "-c", "user.name=test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", *args]
    out, err, status = Open3.capture3(*command, chdir: dir)
    raise "git #{args.join(" ")} failed: #{err}" unless status.success?

    out.strip
  end

  # Yields a throwaway Git repository holding the given files (name => content).
  def with_repo(files = {})
    Dir.mktmpdir do |dir|
      commit_in(dir, files)
      yield dir
    end
  end

  # Commits the given files (name => content) and removals, returns the SHA.
  def commit_in(dir, files = {}, remove: [])
    git(dir, "init", "--quiet") unless File.directory?(File.join(dir, ".git"))
    files.each { |name, content| File.write(File.join(dir, name), content) }
    remove.each { |name| File.delete(File.join(dir, name)) }
    git(dir, "add", "--all")
    git(dir, "commit", "--quiet", "--allow-empty", "-m", "commit")
    git(dir, "rev-parse", "HEAD")
  end
end

module Minitest
  class Test
    include GitHelper
  end
end
