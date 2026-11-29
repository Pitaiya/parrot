# frozen_string_literal: true

require "test_helper"

class FilesTest < Minitest::Test
  def tracked(dir)
    Parrot::Files.tracked(dir)
  end

  def test_lists_tracked_files_with_relative_and_real_paths
    with_repo("a.rb" => "", "b.rb" => "") do |dir|
      entries = tracked(dir)

      assert_equal %w[a.rb b.rb], entries.map(&:path)
      assert_equal File.realpath(File.join(dir, "a.rb")), entries.first.real_path
    end
  end

  def test_leaves_untracked_files_out
    with_repo("a.rb" => "") do |dir|
      File.write(File.join(dir, "untracked.rb"), "")

      assert_equal %w[a.rb], tracked(dir).map(&:path)
    end
  end

  def test_leaves_symlinks_out
    Dir.mktmpdir do |outside|
      File.write(File.join(outside, "secret"), "")
      with_repo("a.rb" => "") do |dir|
        link(File.join(outside, "secret"), File.join(dir, "link.rb"))
        git(dir, "add", "--all")

        assert_equal %w[a.rb], tracked(dir).map(&:path)
      end
    end
  end

  def test_requires_the_root_of_the_checkout
    with_repo("a.rb" => "") do |dir|
      Dir.mkdir(File.join(dir, "sub"))

      error = assert_raises(Parrot::CheckoutError) { tracked(File.join(dir, "sub")) }

      assert_match(/root of the Git checkout/, error.message)
    end
  end

  def test_fails_outside_a_git_checkout
    Dir.mktmpdir do |dir|
      assert_raises(Parrot::CheckoutError) { tracked(dir) }
    end
  end

  private

  def link(target, path)
    File.symlink(target, path)
  rescue NotImplementedError, Errno::EPERM, Errno::EACCES
    skip "symlinks are not available on this system"
  end
end
