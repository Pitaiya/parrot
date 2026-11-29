# frozen_string_literal: true

require "test_helper"

# A release publishes the image of the version in lib/parrot/version.rb, and
# the Action runs that image. These tests keep the pieces from drifting apart.
class ReleaseTest < Minitest::Test
  ROOT = File.expand_path("../..", __dir__)

  def read(path)
    File.read(File.join(ROOT, path))
  end

  def test_the_action_runs_the_image_of_the_current_version
    assert_match(%r{^\s*image: docker://pitaiya/parrot:#{Regexp.escape(Parrot::VERSION)}$}, read("action.yml"))
  end

  def test_the_image_lock_pins_the_current_parrot_version
    assert_includes read("image/Gemfile.lock"), "    parrot (#{Parrot::VERSION})\n"
  end

  def test_the_image_lock_pins_every_scanner_to_a_revision
    lock = read("image/Gemfile.lock")

    assert_match(/revision: \h{40}/, lock)
  end

  def test_the_action_entrypoint_is_executable_in_git
    mode, = git(ROOT, "ls-files", "--stage", "action/entrypoint.sh").split

    assert_equal "100755", mode
  end
end
