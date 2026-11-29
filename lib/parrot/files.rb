# frozen_string_literal: true

require "open3"
require_relative "error"

module Parrot
  class CheckoutError < Error; end

  # The files tracked by a Git checkout, listed once by parrot so that no
  # scanner has to walk the repository itself.
  #
  # Symlinks and paths that resolve outside the checkout are left out: the
  # repository is untrusted input, and a scanner must never read through a
  # link that points elsewhere on the machine.
  module Files
    # `path` is relative to the repository root, `real_path` is absolute.
    Entry = Struct.new(:path, :real_path)

    def self.tracked(root)
      directory = File.realpath(root)
      ensure_root!(directory)

      paths = git(directory, "ls-files", "--cached", "--deduplicate", "-z")
      paths.split("\0").filter_map { |path| entry(directory, path) }
    rescue SystemCallError => e
      raise CheckoutError, "cannot read #{root}: #{e.message}"
    end

    def self.ensure_root!(directory)
      prefix = git(directory, "rev-parse", "--show-prefix")
      raise CheckoutError, "#{directory} must be the root of the Git checkout" unless prefix.chomp.empty?
    end

    def self.git(directory, *)
      out, err, status = Open3.capture3("git", *, chdir: directory)
      raise CheckoutError, "#{directory} is not a Git checkout (#{err.strip})" unless status.success?

      out
    end

    def self.entry(directory, path)
      full_path = File.join(directory, path)
      return nil if File.symlink?(full_path) || !File.file?(full_path)

      real = File.realpath(full_path)
      return nil unless real.start_with?("#{directory.chomp("/")}/")

      Entry.new(path, real)
    end

    private_class_method :ensure_root!, :git, :entry
  end
end
