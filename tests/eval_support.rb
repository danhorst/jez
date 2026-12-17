require "fileutils"
require "json"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "jez_eval"

# Scripted agents and work for testing jez-eval against its real fixtures.
module EvalSupport
  FIXTURES = File.expand_path("../evals/fixtures", __dir__)

  # Records each command and answers with a canned stream-json transcript.
  class RecordingShell
    attr_reader :commands

    def initialize(probe_status: 0)
      @probe_status = probe_status
      @commands = []
    end

    def last_command = commands.last.first

    def probes = commands.map(&:first).select { |argv| argv.last == "--help" }

    def run(*argv, stdin: "", **)
      @commands << [argv, stdin]
      return JezEval::Shell::Result.new("", "", @probe_status) if argv.last == "--help"

      transcript = { type: "result", subtype: "success", session_id: "abc", result: "ok" }.to_json
      JezEval::Shell::Result.new(stdout: transcript, stderr: "", exit_code: 0)
    end
  end

  # Stands in for Claude Code: each phase runs a scripted change in the workspace and records what it "said".
  class ScriptedAgent
    Phase = Data.define(:says, :work, :skills)

    def initialize(*phases)
      @phases = phases
    end

    def rtk_hook = nil

    def prepare(_workspace) = {}

    def converse(_prompt, workspace:, transcript:, **)
      phase = @phases.shift
      phase.work.call(workspace)
      FileUtils.mkdir_p(File.dirname(transcript))
      File.write(transcript, events(phase).map(&:to_json).join("\n"))
      JezEval::Transcript.new(transcript)
    end

    private

    def events(phase)
      loads = phase.skills.map { |skill| { type: "tool_use", name: "Skill", input: { skill: } } }
      [{ type: "assistant", session_id: "session",
         message: { content: [{ type: "text", text: phase.says }, *loads] } },
       { type: "result", subtype: "success", session_id: "session", result: "", total_cost_usd: 0.25,
         usage: { input_tokens: 10, cache_creation_input_tokens: 20, cache_read_input_tokens: 30, output_tokens: 40 } }]
    end
  end

  def recorded_score(directory) = JSON.parse(File.read(File.join(directory, "score.json")))

  def fixture(name) = JezEval::Fixture.load(File.join(FIXTURES, name))

  def phase(says, work = nothing, skills: []) = ScriptedAgent::Phase.new(says:, work:, skills:)

  # A skill condition that installs nothing, for checks that only read what the agent did.
  class StandInSkill < JezEval::Conditions::WithoutSkill
    def name = "skill@stand-in"

    def slug = "skill-stand-in"

    def skill? = true

    def triggers? = true
  end

  def nothing = ->(_workspace) {}

  # Copies files from a fixture's reference solution into the workspace and commits them.
  def commit_reference(fixture_name, *paths, message:)
    lambda do |workspace|
      paths.each { |path| place(workspace, path, File.read(File.join(FIXTURES, fixture_name, "reference", path))) }
      commit(workspace, message)
    end
  end

  def commit_file(path, content, message:)
    lambda do |workspace|
      place(workspace, path, content)
      commit(workspace, message)
    end
  end

  def place(workspace, path, content)
    target = File.join(workspace.root, path)
    FileUtils.mkdir_p(File.dirname(target))
    File.write(target, content)
  end

  def commit(workspace, message)
    workspace.git("add", "--all")
    workspace.git("commit", "--quiet", "--message", message)
  end

  # Runs the trial through every check, or only the named ones.
  def run_trial(fixture, *phases, condition: JezEval::Conditions::WithoutSkill.new, only: nil,
                runner_method: :run_initial)
    trial = JezEval::Trial.new(fixture:, condition:, attempt: 1)
    scorecard = JezEval::Scorecard.for(trial, suite: JezEval::Suite.new)
    JezEval::Runner.new(agent: ScriptedAgent.new(*phases), results: @results)
                   .public_send(runner_method, trial, scorecard: only ? scorecard.only(*Array(only)) : scorecard)
  end

  def in_turn(*works) = ->(workspace) { works.each { |work| work.call(workspace) } }

  def verdict(outcome, check) = outcome.verdicts.find { |each| each.check == check }
end
