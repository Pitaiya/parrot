# frozen_string_literal: true

require "test_helper"

class EnvelopeTest < Minitest::Test
  def with_event(payload)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "event.json")
      File.write(path, JSON.generate(payload))
      yield path, dir
    end
  end

  def test_unknown_outside_github_actions
    Dir.mktmpdir do |dir|
      envelope = Parrot::Envelope.build(dir, {})

      assert_nil envelope[:repo]
      assert_nil envelope[:commit]
      assert_nil envelope[:is_default_branch]
      assert_nil envelope[:pull_request]
      assert_nil envelope[:base_commit]
    end
  end

  def test_reads_commit_from_git_outside_github_actions
    Dir.mktmpdir do |dir|
      commit_in(dir, { "a.txt" => "" })
      envelope = Parrot::Envelope.build(dir, {})

      assert_match(/\A\h{40}\z/, envelope[:commit])
    end
  end

  def test_pull_request_event
    payload = { "pull_request" => { "number" => 7, "head" => { "sha" => "h" * 40 }, "base" => { "sha" => "b" * 40 } } }
    with_event(payload) do |path, dir|
      env = { "GITHUB_EVENT_PATH" => path, "GITHUB_REPOSITORY" => "Pitaiya/x", "GITHUB_REF" => "refs/pull/7/merge",
              "GITHUB_SHA" => "m" * 40 }
      envelope = Parrot::Envelope.build(dir, env)

      assert_equal 7, envelope[:pull_request]
      assert_equal "b" * 40, envelope[:base_commit]
      assert_equal "h" * 40, envelope[:commit]
      refute envelope[:is_default_branch]
      assert_equal "Pitaiya/x", envelope[:repo]
    end
  end

  def test_push_to_default_branch
    with_event({ "repository" => { "default_branch" => "main" } }) do |path, dir|
      env = { "GITHUB_EVENT_PATH" => path, "GITHUB_REF_TYPE" => "branch", "GITHUB_REF_NAME" => "main",
              "GITHUB_REF" => "refs/heads/main", "GITHUB_SHA" => "c" * 40 }
      envelope = Parrot::Envelope.build(dir, env)

      assert envelope[:is_default_branch]
      assert_equal "c" * 40, envelope[:commit]
      assert_nil envelope[:pull_request]
    end
  end

  def test_push_to_another_branch
    with_event({ "repository" => { "default_branch" => "main" } }) do |path, dir|
      env = { "GITHUB_EVENT_PATH" => path, "GITHUB_REF_TYPE" => "branch", "GITHUB_REF_NAME" => "feat/x" }

      refute Parrot::Envelope.build(dir, env)[:is_default_branch]
    end
  end

  def test_ignores_a_malformed_event_file
    Dir.mktmpdir do |dir|
      path = File.join(dir, "event.json")
      File.write(path, "{not json")

      assert_nil Parrot::Envelope.build(dir, { "GITHUB_EVENT_PATH" => path })[:pull_request]
    end
  end
end
