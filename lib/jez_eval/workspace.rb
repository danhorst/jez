require "fileutils"
require "tmpdir"

module JezEval
  # What the agent had committed and left uncommitted at one moment.
  Snapshot = Data.define(:commits, :dirty) do
    def untouched? = commits.empty? && dirty.empty?
  end

  # A fixture's repository copied into its own git repository, with the starting state committed as the base.
  class Workspace
    IDENTITY = { "GIT_AUTHOR_NAME" => "jez-eval", "GIT_AUTHOR_EMAIL" => "jez-eval@example.invalid",
                 "GIT_COMMITTER_NAME" => "jez-eval", "GIT_COMMITTER_EMAIL" => "jez-eval@example.invalid" }.freeze
    ISOLATION = ["-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false"].freeze

    def self.create(fixture, root:, shell: Shell.new)
      FileUtils.mkdir_p(root)
      FileUtils.cp_r(File.join(fixture.repository, "."), root)
      workspace = new(root: File.realpath(root), shell:)
      workspace.git("init", "--quiet", "--initial-branch=main")
      workspace.git("add", "--all")
      workspace.git("commit", "--quiet", "--message", "Start from the #{fixture.name} fixture")
      workspace
    end

    attr_reader :root

    def initialize(root:, shell: Shell.new)
      @root = root
      @shell = shell
    end

    def base = @base ||= git("rev-list", "--max-parents=0", "HEAD").strip

    def head = git("rev-parse", "HEAD").strip

    # Commits since the base, oldest first.
    def commits = git("rev-list", "--reverse", "#{base}..HEAD").lines(chomp: true)

    def snapshot = Snapshot.new(commits:, dirty: git("status", "--porcelain").lines(chomp: true))

    # Files a commit touched, optionally limited by a git diff filter such as "A" or "M".
    def touched(commit, filter: "ACDMR")
      git("diff-tree", "--no-commit-id", "--name-only", "-z", "-r", "--diff-filter=#{filter}", commit).split("\0")
    end

    # Files changed between the base and a revision, optionally limited by a git diff filter; a renamed file
    # counts as added.
    def changed(filter: "ACDM", to: "HEAD")
      git("diff", "--name-only", "-z", "--no-renames", "--diff-filter=#{filter}", base, to).split("\0")
    end

    # Files added since the base, as of a revision, whose paths and contents match the given patterns.
    def added(matching: //, containing: //, at: "HEAD")
      changed(filter: "A", to: at).grep(matching).select { |path| git("show", "#{at}:#{path}").match?(containing) }
    end

    # Keeps a path out of the agent's commits without touching the fixture's own .gitignore.
    def exclude(pattern)
      File.open(File.join(root, ".git", "info", "exclude"), "a") { |file| file.puts(pattern) }
    end

    # Yields a scratch directory holding the tree at a revision, then removes it.
    def export(revision)
      Dir.mktmpdir("jez-eval-export") do |directory|
        archive = File.join(directory, "tree.tar")
        git("archive", "--output", archive, revision)
        run("tar", "-xf", archive, "-C", directory)
        File.delete(archive)
        yield File.realpath(directory)
      end
    end

    # The isolated HEAD is measured against the original workspace's base.
    def at_head
      commit = head
      Dir.mktmpdir("jez-eval-commit") do |directory|
        run("git", "clone", "--quiet", "--no-hardlinks", root, directory)
        snapshot = Workspace.new(root: directory, shell: @shell)
        snapshot.git("checkout", "--quiet", "--detach", commit)
        yield snapshot, base
      end
    end

    def git(*) = run("git", *ISOLATION, *, env: IDENTITY)

    # Runs a command in the workspace and returns its result, whatever it was.
    def execute(*) = @shell.run(*, chdir: root)

    private

    def run(*argv, env: {})
      @shell.run(*argv, chdir: root, env:).output do |failure|
        raise ToolError, "#{argv.first} #{argv.last(2).join(" ")} failed: #{failure.stderr.strip}"
      end
    end
  end
end
