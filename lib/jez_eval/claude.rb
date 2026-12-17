module JezEval
  # Drives Claude Code headlessly in a workspace. Each call is one phase, recorded as stream-json.
  # Only project settings load, so the user's skills, hooks, and instructions stay out of the run.
  # Project settings supply hooks but not permission rules in print mode, so every rule goes on the command line.
  # Allowing ruby already allows arbitrary code; the list exists to keep runs from stalling, not to sandbox them.
  class Claude
    SHELL = %w[git ruby rake bundle mise ls cd cat head tail sed grep wc diff find python3 echo mkdir mv].freeze
    # jez's gate, run from the workspace or from the installed skill's directory; absent without the skill.
    JEZ = [".claude/skills/jez/exe/jez check:*", "exe/jez check:*"].freeze
    TOOLS = (%w[Read Edit Write Glob Grep Skill] + (SHELL + JEZ).map { |command| "Bash(#{command})" })
            .freeze

    RTK_TOOLS = %w[git rake ls read grep wc diff find].map { |command| "Bash(rtk #{command}:*)" }.freeze

    attr_reader :rtk_hook

    def initialize(model: nil, budget: nil, shell: Shell.new, rtk_hook: nil)
      @model = model
      @budget = budget
      @shell = shell
      @rtk_hook = rtk_hook
    end

    def prepare(workspace)
      return { agent: "claude", rtk: false } unless @rtk_hook

      @rtk_hook.install(File.join(workspace.root, ".claude", "settings.json"))
      workspace.exclude(".claude/")
      { agent: "claude", rtk: true }
    end

    def converse(prompt, workspace:, transcript:, session: nil)
      root = workspace.root
      result = @shell.run(*command(session), stdin: prompt, chdir: root, env: Suite.trusting(root))
      File.write(transcript, result.stdout)
      Transcript.new(transcript).tap do |recorded|
        raise ToolError, "claude recorded no session: #{result.stderr.strip}" unless recorded.session_id
      end
    end

    private

    def command(session)
      ["claude", "--print", "--setting-sources", "project", "--output-format", "stream-json", "--verbose",
       "--permission-mode", "acceptEdits", *optional_flags(session), "--allowedTools", *TOOLS,
       *(@rtk_hook ? RTK_TOOLS : [])]
    end

    def optional_flags(session)
      { "--model" => @model, "--max-budget-usd" => @budget&.to_s, "--resume" => session }.compact.flatten
    end
  end
end
