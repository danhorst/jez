require "fileutils"
require "json"

module JezEval
  # Each condition plays one role: #name, #slug, #skill?, #triggers?, #prompt(task), and #prepare(workspace).
  module Conditions
    def self.parse(text)
      return WithoutSkill.new if text == "none"

      revision = text[/\Askill@(.+)\z/, 1] or raise UsageError, "unknown condition #{text}; use none or skill@REVISION"
      SkillAt.new(revision:)
    end

    def self.slug(name) = name.gsub(/[^A-Za-z0-9._-]+/, "-")

    # The agent works with no skill and no hook.
    class WithoutSkill
      def name = "none"

      def slug = name

      def skill? = false

      def triggers? = false

      def prompt(task) = task

      def prepare(_workspace) = nil
    end

    # The agent works with jez as committed at a revision, installed as a project skill with its ratchet hook.
    class SkillAt
      SOURCE = File.expand_path("../..", __dir__)

      def initialize(revision:, shell: Shell.new, source: SOURCE)
        @revision = revision
        @shell = shell
        @source = source
      end

      def name = "skill@#{@revision}"

      def slug = Conditions.slug(name)

      def skill? = true

      # Whether the skill must load on its own, from its description, for the run to count.
      def triggers? = true

      def prompt(task) = task

      def prepare(workspace)
        root = workspace.root
        skill = File.join(root, ".claude", "skills", "jez")
        install(skill)
        File.write(File.join(root, ".claude", "settings.json"), JSON.pretty_generate(settings(skill)))
        workspace.exclude(".claude/")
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
        run("git", "archive", "--output", archive, "#{@revision}:#{prefix}", chdir: top)
        run("tar", "-xf", archive, "-C", skill, chdir: skill)
        File.delete(archive)
      end

      def settings(skill)
        ratchet = { type: "command", command: File.join(skill, "hooks", "ruby-ratchet"), timeout: 120 }
        { hooks: { PostToolUse: [{ matcher: "Edit|Write|MultiEdit", hooks: [ratchet] }] } }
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

      def prompt(task) = "/jez #{task}"

      def prepare(workspace) = @condition.prepare(workspace)
    end
  end
end
