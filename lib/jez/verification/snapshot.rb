require "tmpdir"

module Jez
  module Verification
    # Child Git commands must never inherit a pre-commit hook's index or work tree.
    class IsolatedShell < RubyQuality::Shell
      def initialize(local_names)
        super()
        names = local_names + RubyQuality::Toolchain::INHERITED_BUNDLER + ENV.keys.grep(/\ABUNDLE_/)
        @clean = names.to_h { |name| [name, nil] }
        @clean["CODEX_API_KEY"] = nil
      end

      def run(*, env: {}, **)
        super(*, env: @clean.merge(env), **)
      end
    end

    # Read the caller's active index exactly once, including alternate indexes used by git commit.
    class Snapshot
      attr_reader :base, :tree, :shell

      def initialize(revision:, base:)
        @git = RubyQuality::Shell.new
        @shell = IsolatedShell.new(git("rev-parse", "--local-env-vars").split)
        revision &&= resolve(revision, "commit")
        @tree = revision ? resolve(revision, "tree") : git("write-tree")
        @base = base ? resolve(base, "commit") : parent(revision)
      end

      def policy_text
        return unless @base && !git("ls-tree", @base, "--", ":(top,literal).jez.yml").empty?

        git("show", "#{@base}:.jez.yml")
      end

      def identity = [base, tree, policy_text]

      def cache_path = git("rev-parse", "--path-format=absolute", "--git-path", "jez/verification.json")

      def verify_index
        raise RubyQuality::ToolError, "index changed during verification" unless @tree == git("write-tree")
      end

      def export
        objects = git("rev-parse", "--path-format=absolute", "--git-path", "objects")
        Dir.mktmpdir("jez-verify") do |directory|
          checkout = Checkout.new(File.realpath(directory), @shell)
          checkout.populate(objects, @tree, @base)
          yield checkout
        end
      end

      private

      def parent(revision)
        if revision
          git("rev-list", "--parents", "-1", revision).split[1]
        elsif !git("rev-parse", "--revs-only", "HEAD").empty?
          resolve("HEAD", "commit")
        end
      end

      def resolve(ref, type)
        git("rev-parse", "--verify", "--end-of-options", "#{ref}^{#{type}}")
      end

      def git(*args)
        @git.run("git", *args, chdir: Dir.pwd).output do |error|
          raise RubyQuality::ToolError, error.stderr.strip
        end.chomp
      end
    end

    # A disposable Git repository with its own HEAD, index and working files.
    class Checkout
      IDENTITY = {
        "GIT_AUTHOR_NAME" => "Jez", "GIT_COMMITTER_NAME" => "Jez",
        "GIT_AUTHOR_EMAIL" => "jez@example.invalid", "GIT_COMMITTER_EMAIL" => "jez@example.invalid"
      }.freeze

      attr_reader :root

      def initialize(root, shell)
        @root = root
        @shell = shell
      end

      def populate(objects, tree, base)
        git("init", "--quiet", "--template=")
        File.write(File.join(@root, ".git/objects/info/alternates"), "#{objects}\n")
        parent = base ? ["-p", base] : []
        commit = git("commit-tree", tree, *parent, "-m", "Verify proposed tree").strip
        git("checkout", "--quiet", "--detach", commit)
      end

      def changes = { "added" => paths("AT"), "modified" => paths("M") }

      def paths(filter)
        git("diff-tree", "--root", "--no-commit-id", "--name-only", "--no-renames",
            "--diff-filter=#{filter}", "-r", "-z", "HEAD").split("\0").grep(RubyQuality::Repository::RUBY_FILE)
      end

      def tests(command)
        env = { "MISE_TRUSTED_CONFIG_PATHS" => @root }
        @shell.run("mise", "exec", "--", *command, chdir: @root, env:)
      end

      private

      def git(*args)
        @shell.run("git", "-c", "core.hooksPath=/dev/null", *args, env: IDENTITY, chdir: @root).output do |error|
          raise RubyQuality::ToolError, error.stderr.strip
        end
      end
    end
  end
end
