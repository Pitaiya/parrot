# frozen_string_literal: true

require "test_helper"

class CLITest < Minitest::Test
  def test_version_prints_version
    out, = capture_io { Parrot::CLI.start(["version"]) }

    assert_equal "#{Parrot::VERSION}\n", out
  end

  def test_validate_reports_source
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".parrot"), "debt_analyzer:\n  checks: []\n")
      out, = capture_io { Parrot::CLI.start(["validate", dir]) }

      assert_equal "configuration: .parrot\n", out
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
      File.write(File.join(dir, ".parrot"), "debt_analyzer: [unclosed\n")
      assert_raises(SystemExit) do
        capture_io { Parrot::CLI.start(["validate", dir]) }
      end
    end
  end

  def test_scanners_lists_discovered_scanners
    Parrot::Scanners.reset!
    out, = capture_io { Parrot::CLI.start(["scanners"]) }

    assert_includes out.lines.map(&:chomp), "fake"
  end

  def test_scan_prints_json_report_and_exits_zero_with_findings
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "service.yaml"), "id: billing\n")
      File.write(File.join(dir, "x.debt"), "")
      out, err = capture_io { Parrot::CLI.start(["scan", "fake", dir]) }
      report = JSON.parse(out)

      assert_equal 1, report["findings"].size
      assert_equal "billing", report["findings"].first["service_id"]
      assert_match(/1 finding\(s\)/, err)
    end
  end

  def test_scan_writes_report_to_output_file
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "service.yaml"), "id: billing\n")
      target = File.join(dir, "report.json")
      out, = capture_io { Parrot::CLI.start(["scan", "fake", dir, "--output", target]) }

      assert_empty out
      assert_equal "fake", JSON.parse(File.read(target))["scanner"]
    end
  end

  def test_scan_compares_with_the_base_option
    Dir.mktmpdir do |dir|
      base = commit_in(dir, { "service.yaml" => "id: billing\n", "a.debt" => "" })
      commit_in(dir, { "b.debt" => "" })
      out, = capture_io { Parrot::CLI.start(["scan", "fake", dir, "--base", base]) }
      report = JSON.parse(out)

      assert_equal 1, report["comparison"]["new"]
      assert_equal %w[existing new], report["findings"].map { |finding| finding["status"] }.sort
    end
  end

  def test_scan_unknown_scanner_fails
    Dir.mktmpdir do |dir|
      assert_raises(SystemExit) do
        capture_io { Parrot::CLI.start(["scan", "nope", dir]) }
      end
    end
  end

  def test_scan_fails_when_path_is_not_a_directory
    assert_raises(SystemExit) do
      capture_io { Parrot::CLI.start(%w[scan fake does-not-exist]) }
    end
  end
end
