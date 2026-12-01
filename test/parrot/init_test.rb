# frozen_string_literal: true

require "test_helper"

class InitTest < Minitest::Test
  def start(*args)
    capture_io { Parrot::CLI.start(args) }
  end

  def test_init_writes_a_parrot_file_listing_every_scanner
    Dir.mktmpdir do |dir|
      out, = start("init", dir)

      assert_equal "wrote .parrot with: fake, other\n", out
      assert_equal %w[fake other], Parrot::Config::Loader.new(dir).load.scanner_ids
    end
  end

  def test_init_only_lists_the_chosen_scanners
    Dir.mktmpdir do |dir|
      start("init", dir, "--only", "other")

      assert_equal %w[other], Parrot::Config::Loader.new(dir).load.scanner_ids
    end
  end

  def test_init_refuses_to_replace_an_existing_file
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".parrot"), "scanners:\n  fake:\n")

      assert_raises(SystemExit) { start("init", dir, "--only", "other") }
      assert_equal %w[fake], Parrot::Config::Loader.new(dir).load.scanner_ids
    end
  end

  def test_init_force_replaces_an_existing_file
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".parrot"), "scanners:\n  fake:\n")
      start("init", dir, "--only", "other", "--force")

      assert_equal %w[other], Parrot::Config::Loader.new(dir).load.scanner_ids
    end
  end

  def test_init_rejects_an_unknown_scanner_without_writing
    Dir.mktmpdir do |dir|
      assert_raises(SystemExit) { start("init", dir, "--only", "nope") }
      refute File.exist?(File.join(dir, ".parrot"))
    end
  end

  def test_init_warns_when_service_yaml_also_defines_scanners
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "service.yaml"), "scanners:\n  fake:\n")
      _, err = start("init", dir, "--only", "other")

      assert_match(/service.yaml also defines scanners/, err)
    end
  end

  def test_init_writes_unix_line_endings
    Dir.mktmpdir do |dir|
      start("init", dir)

      refute_includes File.binread(File.join(dir, ".parrot")), "\r"
    end
  end

  def test_init_rejects_a_missing_directory
    assert_raises(SystemExit) { start("init", File.join(Dir.tmpdir, "parrot-missing-dir")) }
  end
end
