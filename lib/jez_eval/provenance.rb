require "digest"
require "json"

module JezEval
  # Hash the names, types and contents of the files used by an experiment.
  # Paths are relative so a checkout in a different directory compares equal.
  class Fingerprint
    def initialize(root)
      @root = root
    end

    def digest(paths)
      Digest::SHA256.hexdigest(JSON.generate(paths.sort.map { |path| entry(path) }))
    end

    def tree
      digest(Dir.glob("**/*", File::FNM_DOTMATCH, base: @root).reject { |path| path == "." })
    end

    private

    def entry(path)
      file = File.join(@root, path)
      return [path, "link", File.readlink(file)] if File.symlink?(file)
      return [path, "directory"] if File.directory?(file)

      [path, File.executable?(file), Digest::SHA256.file(file).hexdigest]
    end
  end

  # Checkout and tool versions used by the evaluator, independent of the skill under test.
  class Provenance
    ROOT = File.expand_path("../..", __dir__)
    ANALYZERS = %w[flay flog reek rubocop].freeze
    INPUTS = %w[lib/**/*.rb evals/faults/*.yml bin/jez-eval scripts/*.rb exe/jez
                .reek.yml .rubocop.yml Gemfile Gemfile.lock mise.toml].freeze

    def initialize(shell: Shell.new)
      @shell = shell
    end

    def evaluator
      { commit: git("rev-parse", "HEAD").strip, dirty: !git("status", "--porcelain").empty?,
        sha256: Fingerprint.new(ROOT).digest(Dir.glob(INPUTS, base: ROOT)), ruby: RUBY_DESCRIPTION,
        locked_analyzers: analyzers }
    end

    def version(executable)
      text = @shell.run(executable, "--version", chdir: ROOT).output { return }
      text[/\b\d+\.\d+\.\d+[\w.+-]*/]
    rescue ToolError
      nil
    end

    private

    def analyzers
      locked = File.read(File.join(ROOT, "Gemfile.lock"))
      ANALYZERS.to_h { |name| [name, locked[/^    #{name} \(([^)]+)\)/, 1]] }
    end

    def git(*args)
      @shell.run("git", *args, chdir: ROOT).output { |error| raise ToolError, error.stderr.strip }
    end
  end
end
