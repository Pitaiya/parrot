# frozen_string_literal: true

require "test_helper"

class CLITest < Minitest::Test
  def start(*args)
    capture_io { Parrot::CLI.start(args) }
  end

  def test_version_prints_version
    out, = start("version")

    assert_equal "#{Parrot::VERSION}\n", out
  end

  def test_validate_reports_source
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".parrot"), "scanners:\n  debt:\n")
      out, = start("validate", dir)

      assert_equal "configuration: .parrot\n", out
    end
  end

  def test_validate_warns_when_no_configuration
    Dir.mktmpdir do |dir|
      out, err = start("validate", dir)

      assert_equal "configuration: none\n", out
      assert_match(/warning: no scanners configuration found/, err)
    end
  end

  def test_validate_fails_on_invalid_yaml
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".parrot"), "scanners: [unclosed\n")

      assert_raises(SystemExit) { start("validate", dir) }
    end
  end

  def test_scanners_lists_discovered_scanners
    Parrot::Scanners.reset!
    out, = start("scanners")

    assert_equal %w[fake other], out.lines.map(&:chomp)
  end

  def test_scan_prints_json_report_and_exits_zero_with_findings
    with_repo("service.yaml" => "id: billing\n", "x.debt" => "") do |dir|
      out, err = start("scan", dir, "--only", "fake")
      report = JSON.parse(out)

      assert_equal 1, report["findings"].size
      assert_equal "billing", report["findings"].first["service_id"]
      assert_match(/1 finding\(s\)/, err)
    end
  end

  def test_scan_runs_every_scanner_without_only
    with_repo("service.yaml" => "id: billing\n", "x.debt" => "", "y.other" => "") do |dir|
      out, = start("scan", dir)
      report = JSON.parse(out)

      assert_equal %w[fake other], report["scanners"]
      assert_equal 2, report["findings"].size
    end
  end

  def test_scan_only_accepts_several_scanners
    with_repo("service.yaml" => "id: billing\n") do |dir|
      out, = start("scan", dir, "--only", "other", "fake")

      assert_equal %w[other fake], JSON.parse(out)["scanners"]
    end
  end

  def test_scan_writes_report_to_output_file
    with_repo("service.yaml" => "id: billing\n") do |dir|
      target = File.join(Dir.tmpdir, "parrot-report-#{File.basename(dir)}.json")
      out, = start("scan", dir, "--output", target)

      assert_empty out
      assert_equal %w[fake other], JSON.parse(File.read(target))["scanners"]
    ensure
      FileUtils.rm_f(target)
    end
  end

  def test_scan_compares_with_the_base_option
    Dir.mktmpdir do |dir|
      base = commit_in(dir, { "service.yaml" => "id: billing\n", "a.debt" => "" })
      commit_in(dir, { "b.debt" => "" })
      out, = start("scan", dir, "--only", "fake", "--base", base)
      report = JSON.parse(out)

      assert_equal 1, report["comparison"]["new"]
      assert_equal %w[existing new], report["findings"].map { |finding| finding["status"] }.sort
    end
  end

  def test_scan_unknown_scanner_fails
    with_repo do |dir|
      assert_raises(SystemExit) { start("scan", dir, "--only", "nope") }
    end
  end

  def test_scan_fails_when_path_is_not_a_directory
    assert_raises(SystemExit) { start("scan", "does-not-exist") }
  end

  def test_scan_reports_evidence_that_cannot_be_serialized_instead_of_crashing
    with_repo(".parrot" => "scanners:\n  fake:\n    mode: nan_evidence\n", "x.debt" => "") do |dir|
      _out, err = capture_io do
        assert_raises(SystemExit) { Parrot::CLI.start(["scan", dir]) }
      end

      assert_match(/NaN|nan/i, err)
    end
  end
end
