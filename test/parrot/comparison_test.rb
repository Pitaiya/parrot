# frozen_string_literal: true

require "test_helper"

class ComparisonTest < Minitest::Test
  TODAY = Date.new(2026, 11, 29)
  SERVICE = { "service.yaml" => "id: s\n" }.freeze

  def run_scanner(dir, env: {}, base: nil)
    Parrot::Runner.new(root: dir, today: TODAY, env: env).run(only: %w[fake], base: base)
  end

  def statuses(report)
    report[:findings].to_h { |finding| [finding[:location][:path], finding[:status]] }
  end

  def test_marks_new_and_existing_findings_against_the_base
    Dir.mktmpdir do |dir|
      base = commit_in(dir, SERVICE.merge("a.debt" => ""))
      commit_in(dir, { "b.debt" => "" })
      report = run_scanner(dir, base: base)

      assert_equal({ "a.debt" => "existing", "b.debt" => "new" }, statuses(report))
      assert_equal({ base_commit: base, new: 1, existing: 1, resolved: 0 }, report[:comparison])
    end
  end

  def test_counts_resolved_findings
    Dir.mktmpdir do |dir|
      base = commit_in(dir, SERVICE.merge("a.debt" => "", "b.debt" => ""))
      commit_in(dir, {}, remove: ["b.debt"])
      report = run_scanner(dir, base: base)

      assert_equal({ "a.debt" => "existing" }, statuses(report))
      assert_equal 1, report[:comparison][:resolved]
    end
  end

  def test_a_finding_that_moves_is_still_existing
    Dir.mktmpdir do |dir|
      base = commit_in(dir, SERVICE.merge("a.debt" => ""))
      commit_in(dir, { "a.debt" => "changed content does not matter" })

      assert_equal({ "a.debt" => "existing" }, statuses(run_scanner(dir, base: base)))
    end
  end

  def test_uses_the_pull_request_base_automatically
    Dir.mktmpdir do |dir|
      base = commit_in(dir, SERVICE.merge("a.debt" => ""))
      commit_in(dir, { "b.debt" => "" })
      event = File.join(dir, "..", "event-#{File.basename(dir)}.json")
      File.write(event, JSON.generate({ "pull_request" => { "number" => 3, "base" => { "sha" => base } } }))
      report = run_scanner(dir, env: { "GITHUB_EVENT_PATH" => event })

      assert_equal 3, report[:pull_request]
      assert_equal({ "a.debt" => "existing", "b.debt" => "new" }, statuses(report))
    ensure
      File.delete(event) if event && File.exist?(event)
    end
  end

  def test_no_comparison_without_a_base
    Dir.mktmpdir do |dir|
      commit_in(dir, SERVICE.merge("a.debt" => ""))
      report = run_scanner(dir)

      refute report.key?(:comparison)
      assert_nil report[:findings].first[:status]
    end
  end

  def test_unavailable_base_skips_the_comparison_with_a_warning
    Dir.mktmpdir do |dir|
      commit_in(dir, SERVICE.merge("a.debt" => ""))
      report = run_scanner(dir, base: "f" * 40)

      refute report.key?(:comparison)
      assert(report[:warnings].any? { |warning| warning.start_with?("comparison skipped") })
      assert_equal 1, report[:findings].size
    end
  end

  def test_the_scanned_repository_is_left_untouched
    Dir.mktmpdir do |dir|
      base = commit_in(dir, SERVICE.merge("a.debt" => ""))
      before = git(dir, "for-each-ref")
      run_scanner(dir, base: base)

      refute File.exist?(File.join(dir, ".git", "worktrees"))
      assert_equal before, git(dir, "for-each-ref")
      assert_empty git(dir, "status", "--porcelain")
    end
  end

  def test_fetches_the_base_commit_when_the_checkout_is_shallow
    Dir.mktmpdir do |origin|
      base = commit_in(origin, SERVICE.merge("a.debt" => ""))
      commit_in(origin, { "b.debt" => "" })
      Dir.mktmpdir do |dir|
        git(dir, "clone", "--quiet", "--depth=1", file_url(origin), ".")
        report = run_scanner(dir, base: base)

        assert_equal({ "a.debt" => "existing", "b.debt" => "new" }, statuses(report))
      end
    end
  end

  private

  def file_url(path)
    path = File.expand_path(path)
    path.start_with?("/") ? "file://#{path}" : "file:///#{path}"
  end
end
