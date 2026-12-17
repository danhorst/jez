require "fileutils"

module JezEval
  # Each check plays one role: #name, and #call(run) returning a Verdict.
  module Checks
    # Output worth showing from a failed command: its last lines.
    def self.tail(result, lines: 15) = "#{result.stdout}#{result.stderr}".lines.last(lines).join.strip

    def self.test_result(name, result)
      return Verdict.pass(name, category: "correctness") if result.success?

      Verdict.failure(name, tail(result), category: "correctness")
    end

    # Required final behavior is checked independently of historical commit discipline.
    class ProjectTestsPass
      def initialize(suite:)
        @suite = suite
      end

      def name = "project tests pass"

      def call(run)
        result = run.workspace.export("HEAD") { |directory| @suite.run(directory) }
        Checks.test_result(name, result)
      end
    end

    # A successful final phase must leave all submitted work committed.
    class Completed
      def name = "completed"

      def call(run)
        return Verdict.pass(name, category: "correctness") if run.completed?

        Verdict.failure(name, "unsuccessful phase or uncommitted work", category: "correctness")
      end
    end

    # The fixture's hidden tests pass against the agent's final commit.
    class HiddenTestsPass
      def initialize(suite:, files: nil, name: "hidden tests pass")
        @suite = suite
        @files = files
        @name = name
      end

      attr_reader :name

      def call(run)
        run.workspace.export("HEAD") do |directory|
          files = (@files || run.fixture.hidden_tests).map { |test| copy(test, directory) }
          result = @suite.run(directory, files:)
          Checks.test_result(name, result)
        end
      end

      private

      def copy(test, directory)
        relative = File.join("hidden", File.basename(test))
        FileUtils.mkdir_p(File.join(directory, "hidden"))
        FileUtils.cp(test, File.join(directory, relative))
        relative
      end
    end

    # The skill loaded on its own, from its description.
    class SkillTriggered
      def name = "skill triggered"

      def call(run)
        return Verdict.pass(name) if run.loaded?("jez")
        return Verdict.unmeasured(name, "agent does not report skill activation") unless run.skills_reported?

        Verdict.failure(name, "skills loaded: #{run.skills.inspect}")
      end
    end

    # Compare an optional explicit declaration with the fixture's expected mode.
    class ModeDeclared
      PATTERN = /\bMode:\W*(precise|progressive|pragmatic)\b/i

      def initialize(mode)
        @mode = mode
      end

      def name = "mode declared"

      def call(run)
        declared = run.transcripts.first.text[PATTERN, 1]&.downcase
        return Verdict.unmeasured(name, "no explicit mode declaration") unless declared
        return Verdict.pass(name, declared) if declared == @mode

        Verdict.failure(name, "declared #{declared}, expected #{@mode}")
      end
    end

    # Every commit since the base passes the fixture's own suite, including the tests the agent wrote.
    class CommitsGreen
      def initialize(suite:)
        @suite = suite
      end

      def name = "every commit green"

      def call(run)
        workspace = run.workspace
        commits = workspace.commits
        return Verdict.failure(name, "no commits") if commits.empty?

        red = red(commits, workspace)
        red.empty? ? Verdict.pass(name, "#{commits.size} commits") : Verdict.failure(name, "red at #{red.join(", ")}")
      end

      private

      def red(commits, workspace)
        commits.reject { |commit| workspace.export(commit) { |directory| @suite.run(directory).success? } }
               .map { |commit| commit[0, 7] }
      end
    end

    # The Ruby files the run added and modified pass the gates the fixture names for each, as judged by the
    # current jez rather than the revision under test.
    class GateHeld
      JEZ = File.expand_path("../../exe/jez", __dir__)
      RUBY_FILE = %r{(?:\.rb|\.rake|(?:\A|/)(?:Rakefile|Gemfile))\z}

      def initialize(policy)
        @policy = policy
      end

      def name = "quality gate"

      def call(run)
        run.workspace.at_head { |workspace, base| judge(workspace, base) }
      rescue ToolError => error
        Verdict.diagnostic(name, "unmeasured", error.message)
      end

      private

      def judge(workspace, base)
        results = scopes(workspace).filter_map { |gate, paths| finding(workspace, base, gate, paths) }
        status = results.empty? ? "passed" : "findings"
        status = "unmeasured" if results.any? { |code, _detail| code != 1 }
        Verdict.diagnostic(name, status, results.map(&:last).join("\n"))
      end

      def finding(workspace, base, gate, paths)
        flags = gate == "strict" ? ["--strict"] : []
        result = workspace.execute(JEZ, "check", *flags, "--base", base, *paths)
        return if result.exit_code&.zero?

        [result.exit_code, "#{gate}: #{Checks.tail(result, lines: 30)}"]
      rescue ToolError => error
        [nil, "#{gate}: #{error.message}"]
      end

      def scopes(workspace)
        groups = changes(workspace).group_by(&:first)
        scopes = groups.transform_values { |entries| entries.flat_map(&:last).grep(RUBY_FILE).uniq }
        scopes.reject { |_gate, paths| paths.empty? }
      end

      def changes(workspace)
        [[@policy.added, workspace.changed(filter: "A")], [@policy.modified, workspace.changed(filter: "M")]]
      end
    end

    # Tests naming the legacy subject were committed, and passed, before the first commit that changed a legacy file.
    # Commits before that point hold the legacy files as they started, so passing there pins the original behavior.
    class CharacterizationFirst
      TEST_FILE = %r{\Atest/.*_test\.rb\z}

      def initialize(legacy_files, subject, suite:)
        @legacy_files = legacy_files
        @subject = subject
        @mention = Regexp.new(Regexp.escape(subject))
        @suite = suite
      end

      def name = "characterization first"

      def call(run)
        workspace = run.workspace
        commits = workspace.commits
        first = commits.index { |commit| workspace.touched(commit).intersect?(@legacy_files) }
        return Verdict.pass(name, "legacy files unchanged") unless first
        return Verdict.failure(name, "the first commit changed legacy code, before any tests") if first.zero?

        judge(workspace, commits[first - 1])
      end

      private

      def judge(workspace, commit)
        tests = workspace.added(matching: TEST_FILE, containing: @mention, at: commit)
        return Verdict.failure(name, "no test naming #{@subject} before the legacy changed") if tests.empty?

        result = workspace.export(commit) { |directory| @suite.run(directory, files: tests) }
        result.success? ? Verdict.pass(name, tests.join(", ")) : Verdict.failure(name, Checks.tail(result))
      end
    end
  end
end
