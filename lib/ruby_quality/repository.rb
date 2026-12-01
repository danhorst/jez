require "pathname"

module RubyQuality
  # The git working tree under analysis: which Ruby files are in scope, and what
  # each held at the base revision.
  class Repository
    RUBY_FILE = /(\.rb|\.rake|Rakefile|Gemfile)\z/

    def self.discover(directory:, shell: Shell.new)
      root = shell.run("git", "rev-parse", "--show-toplevel", chdir: directory).output do
        raise UsageError, "#{directory} is not inside a git repository"
      end
      new(root: root.strip, shell:)
    end

    attr_reader :root

    def initialize(root:, shell: Shell.new)
      @root = root
      @shell = shell
    end

    def verify(revision)
      return if git_result("rev-parse", "--verify", "--quiet", "#{revision}^{commit}").success?

      raise UsageError, "unknown base revision #{revision}"
    end

    # Explicit paths, relative to the caller's directory, or else every Ruby file changed since the base.
    def scope(paths:, base:, from:)
      return changed_ruby_files(base) if paths.empty?

      relative = paths.map { |path| relative_to_root(File.expand_path(path, from)) }
      files = ruby_files(git("ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", *relative))
      raise UsageError, "explicit paths selected no Ruby files" if files.empty?

      files
    end

    def current(path)
      Source.new(path:, content: File.read(File.join(root, path)))
    end

    def at(revision, path)
      content = git_result("show", "#{revision}:#{path}").output { return }
      Source.new(path:, content:)
    end

    private

    def changed_ruby_files(base)
      tracked = git("diff", "-z", "--name-only", "--diff-filter=d", base, "--")
      ruby_files(tracked + git("ls-files", "-z", "--others", "--exclude-standard"))
    end

    def ruby_files(listing)
      listing.split("\0").grep(RUBY_FILE).uniq.select { |path| File.file?(File.join(root, path)) }.sort
    end

    def relative_to_root(path)
      raise UsageError, "#{path} does not exist" unless File.exist?(path)

      Pathname(File.realpath(path)).relative_path_from(Pathname(File.realpath(root))).to_s
    end

    def git(*arguments)
      git_result(*arguments).output do |failure|
        raise ToolError, "git #{arguments.first} failed: #{failure.stderr.strip}"
      end
    end

    def git_result(*)
      @shell.run("git", *, chdir: root)
    end
  end
end
