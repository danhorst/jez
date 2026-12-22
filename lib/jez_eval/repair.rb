require "shellwords"
require "tmpdir"
require_relative "repair_plan"
require_relative "public_examples"

module JezEval
  # Enforce the fixture's public checks at commit time and independently after each turn.
  class PublicChecks
    def initialize(workspace, policy)
      @root = workspace.root
      @command = [Checks::GateHeld::JEZ, "verify", "--base", workspace.base]
      @command << "--strict" if policy.modified == "strict"
    end

    def install
      hook = File.join(@root, ".git/hooks/pre-commit")
      File.open(hook, "wx", 0o755) { |file| file.puts "#!/bin/sh", "exec #{Shellwords.join(@command)} --staged" }
    rescue SystemCallError => error
      raise ToolError, "cannot install verification hook: #{error.message}"
    end

    def measure(workspace, outcome)
      dirty = workspace.snapshot.dirty
      commit = workspace.head
      report = dirty.empty? ? check("--commit", commit) : proposed
      report.merge(dirty:, commit:, outcome:)
    rescue ToolError, JSON::ParserError => error
      { exit_code: 2, error: error.message }
    end

    private

    def proposed
      Dir.mktmpdir("jez-index") do |directory|
        env = { "GIT_INDEX_FILE" => File.join(directory, "index") }
        git(env, "read-tree", "HEAD")
        git(env, "add", "--all")
        check("--staged", env:)
      end
    end

    def git(env, *)
      Shell.new.run("git", *Workspace::ISOLATION, *, env:, chdir: @root).output do |result|
        raise ToolError, result.stderr
      end
    end

    def check(*, env: {})
      result = Shell.new.run(*@command, "--json", *, env:, chdir: @root)
      JSON.parse(result.stdout, symbolize_names: true)
    end
  end

  # Each stage has its own public examples and history of previous repair attempts.
  StageChecks = Data.define(:checks, :examples, :plan) do
    def measure(run)
      report = checks.measure(run.workspace, run.transcripts.last.outcome)
      return report if report[:exit_code] == 2 || report[:outcome] != "success"

      examples.verify(report)
    end

    def request(report, turn, remaining)
      examples.publish
      budget = remaining == 1 ? "Final repair turn." : "Repair turns left including this one: #{remaining}."
      plan.request(**report, hint: [budget, RepairPlan.edit_hint(turn)])
    end
  end

  # Keep private grading evidence outside the feedback path.
  class Repair
    def initialize(agent, directory, stage)
      @agent = agent
      @directory = directory
      @stage = stage
      @seen = []
    end

    def perform(run, checks, limit)
      stage = StageChecks.new(checks, PublicExamples.new(run, @stage), RepairPlan.new)
      report = inspect_turn(stage, run)
      limit.downto(1).with_index(1) do |remaining, number|
        break unless retryable?(report, run)

        run = resume(run, stage.request(report, run.transcripts.last, remaining), number)
        report = inspect_turn(stage, run)
      end
      [run, [verdict(report)]]
    end

    private

    def inspect_turn(stage, run)
      report = stage.measure(run)
      File.open(artifact("verification.jsonl"), "a") { |file| file.puts JSON.generate(report.merge(stage: @stage)) }
      report
    end

    def passed?(report)
      report[:exit_code].zero? && report[:dirty].empty? && report[:outcome] == "success"
    end

    def verdict(report)
      status = passed?(report) ? "passed" : "failed"
      status = "unmeasured" if report[:exit_code] == 2
      Verdict.new("public verification", "verification", @stage, status, "See verification.jsonl")
    end

    def retryable?(report, run)
      return false if passed?(report) || report[:exit_code] == 2
      return false unless report[:outcome] == "success" && run.transcripts.last.session_id

      key = report.values_at(:tree, :dirty)
      return false if @seen.include?(key)

      @seen << key
    end

    def artifact(name) = File.join(@directory, name)

    def agent_for(request)
      request.structural && @agent.is_a?(Codex) ? @agent.structural_agent : @agent
    end

    def resume(run, request, number)
      transcript = artifact("repair-#{@stage}-#{number}.jsonl")
      File.write(artifact("repair-#{@stage}-#{number}.txt"), request.prompt)
      response = agent_for(request).converse(request.prompt, transcript:, **run.continuation_context)
      run.with_transcript(response)
    end
  end

  # Optional verification applies identically to both drivers, after any plan approval.
  class VerifiedAgent
    def initialize(agent, limit)
      @agent = agent
      @limit = limit
      @checks = nil
    end

    def prepare(workspace, trial)
      if @limit
        @checks = PublicChecks.new(workspace, trial.fixture.expectations.gate)
        @checks.install
      end
      @agent.prepare(workspace)
    end

    def converse(...) = @agent.converse(...)

    def verify(run, directory, stage)
      return [run, []] unless @limit

      Repair.new(@agent, directory, stage).perform(run, @checks, @limit)
    end
  end
end
