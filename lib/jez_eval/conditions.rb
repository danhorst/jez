require "fileutils"
require "json"

module JezEval
  # Each condition plays one role: #name, #slug, #skill?, #triggers?, #prompt(task), and #prepare(workspace).
  module Conditions
    # Skill discovery and explicit invocation differ between the two clients.
    Layout = Data.define(:directory, :invocation)
    CLAUDE = Layout.new(".claude", "/jez")
    CODEX = Layout.new(".agents", "$jez")

    def self.parse(text, layout: CLAUDE)
      return WithoutSkill.new if text == "none"

      revision = text[/\Askill@(.+)\z/, 1] or raise UsageError, "unknown condition #{text}; use none or skill@REVISION"
      SkillAt.new(revision:, layout:)
    end

    def self.slug(name) = name.gsub(/[^A-Za-z0-9._-]+/, "-")

    # The agent works with no skill and no hook.
    class WithoutSkill
      def name = "none"

      def slug = name

      def commit = nil

      def skill? = false

      def triggers? = false

      def prompt(task) = task

      def prepare(_workspace) = nil
    end

    # The agent works with jez as committed at a revision, installed as a project skill with its ratchet hook.
    class SkillAt
      SOURCE = File.expand_path("../..", __dir__)

      def initialize(revision:, layout: CLAUDE, shell: Shell.new, source: SOURCE)
        @revision = revision
        @layout = layout
        @shell = shell
        @source = source
      end

      def name = "skill@#{@revision}"

      def slug = Conditions.slug(name)

      def skill? = true

      # Whether the skill must load on its own, from its description, for the run to count.
      def triggers? = true

      def prompt(task) = task

      def invocation = @layout.invocation

      # Resolve once before the first trial, even if the branch moves during a batch.
      def commit
        @commit ||= run("git", "rev-parse", "--verify", "--end-of-options", "#{@revision}^{commit}",
                        chdir: @source).strip
      end

      def prepare(workspace)
        root = workspace.root
        skill = File.join(root, @layout.directory, "skills", "jez")
        install(skill)
        install_claude_hook(root, skill) if @layout == CLAUDE
        workspace.exclude("#{@layout.directory}/")
      end

      private

      def install(skill)
        unpack(skill)
        # Evaluation tasks, hidden tests, and references must not ship inside the agent's skill.
        FileUtils.rm_rf([File.join(skill, "evals"), File.join(skill, "tests")])
        run("mise", "exec", "--", "bundle", "install", "--quiet", chdir: skill)
      end

      def unpack(skill)
        FileUtils.mkdir_p(skill)
        archive = File.join(skill, "skill.tar")
        top, prefix = run("git", "rev-parse", "--show-toplevel", "--show-prefix", chdir: @source).lines(chomp: true)
        # git archive limits itself to the directory it runs in, so name the skill's tree from the top.
        run("git", "archive", "--output", archive, "#{commit}:#{prefix}", chdir: top)
        run("tar", "-xf", archive, "-C", skill, chdir: skill)
        File.delete(archive)
      end

      def install_claude_hook(root, skill)
        ratchet = { type: "command", command: File.join(skill, "hooks", "ruby-ratchet"), timeout: 120 }
        settings = { hooks: { PostToolUse: [{ matcher: "Edit|Write|MultiEdit", hooks: [ratchet] }] } }
        File.write(File.join(root, ".claude", "settings.json"), JSON.pretty_generate(settings))
      end

      def run(*argv, chdir:)
        @shell.run(*argv, chdir:, env: Suite.trusting(chdir)).output do |failure|
          raise ToolError, "#{argv.first(3).join(" ")} failed for #{name}: #{failure.stderr.strip}"
        end
      end
    end

    # A skill condition whose prompt names the skill, so the run measures its content rather than its triggering.
    class Invoked
      def initialize(condition)
        @condition = condition
      end

      def name = "#{@condition.name}+invoke"

      def slug = Conditions.slug(name)

      def skill? = true

      def triggers? = false

      def prompt(task) = "#{@condition.invocation} #{task}"

      def commit = @condition.commit

      def prepare(workspace) = @condition.prepare(workspace)
    end
  end
end
