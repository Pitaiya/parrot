# frozen_string_literal: true

require "test_helper"

class CLITest < Minitest::Test
  def test_version_prints_version
    out, = capture_io { Parrot::CLI.start(["version"]) }

    assert_equal "#{Parrot::VERSION}\n", out
  end

  def test_validate_reports_source
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".pitaiya"), "debt_analyzer:\n  checks: []\n")
      out, = capture_io { Parrot::CLI.start(["validate", dir]) }

      assert_equal "configuration: .pitaiya\n", out
    end
  end

  def test_validate_warns_when_no_configuration
    Dir.mktmpdir do |dir|
      out, err = capture_io { Parrot::CLI.start(["validate", dir]) }

      assert_equal "configuration: none\n", out
      assert_match(/warning: no debt_analyzer configuration found/, err)
    end
  end

  def test_validate_fails_on_invalid_yaml
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".pitaiya"), "debt_analyzer: [unclosed\n")
      assert_raises(SystemExit) do
        capture_io { Parrot::CLI.start(["validate", dir]) }
      end
    end
  end

  def test_scan_debt_is_not_implemented_yet
    assert_raises(SystemExit) do
      capture_io { Parrot::CLI.start(%w[scan debt]) }
    end
  end
end
