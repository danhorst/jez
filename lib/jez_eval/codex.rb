require "json"
require "shellwords"

module JezEval
  # Private user settings keep personal skills and hooks out of both conditions.
  # The same home persists across approval and follow-up turns in this trial.
  class CodexHome
    def initialize(root)
      @root = root
      @home = File.join(File.dirname(root), "codex-home")
    end

    def prepare
      Dir.mkdir(@home, 0o700)
      install_ratchet if File.file?(ratchet)
    rescue SystemCallError => error
      raise ToolError, "cannot create a fresh Codex home: #{error.message}"
    end

    def environment
      Suite.trusting(@root).merge(Workspace::IDENTITY).merge(
        "CODEX_HOME" => @home, "HOME" => @home, "CODEX_API_KEY" => ENV.fetch("CODEX_API_KEY", nil),
        "MISE_DATA_DIR" => ENV.fetch("MISE_DATA_DIR", File.expand_path("~/.local/share/mise"))
      )
    end

    def sessions = File.join(@home, "sessions")

    def hook_flags
      File.file?(hooks) ? ["--dangerously-bypass-hook-trust"] : []
    end

    private

    def hooks = File.join(@home, "hooks.json")

    def ratchet = File.join(@root, ".agents", "skills", "jez", "hooks", "ruby-ratchet")

    def install_ratchet
      command = { type: "command", command: Shellwords.escape(ratchet), timeout: 120 }
      group = { matcher: "^apply_patch$", hooks: [command] }
      File.write(hooks, JSON.pretty_generate(hooks: { PostToolUse: [group] }))
    end
  end

  # Runs the local Codex CLI with a writable fixture and its Git metadata.
  class Codex
    # Implementation and optional structural repair roles for one trial.
    Models = Data.define(:primary, :structural)

    def initialize(model: nil, structural_model: nil, shell: Shell.new)
      @models = Models.new(model, structural_model)
      @shell = shell
    end

    def structural_agent
      return self unless @models.structural

      Codex.new(model: @models.structural, shell: @shell)
    end

    def prepare(workspace)
      home_for(workspace).prepare
      "codex"
    end

    def converse(prompt, workspace:, transcript:, session: nil)
      root = workspace.root
      home = home_for(workspace)
      result = @shell.run(*command(home, session), stdin: prompt, chdir: root, env: home.environment)
      File.write(transcript, result.stdout)
      recorded = CodexTranscript.new(transcript, session:, exit_code: result.exit_code,
                                                 sessions: home.sessions, requested_model: @models.primary)
      raise ToolError, "codex recorded no thread: #{result.stderr.strip}" unless recorded.session_id

      recorded
    end

    private

    def home_for(workspace) = CodexHome.new(workspace.root)

    def command(home, session)
      flags = @models.primary ? ["--model", @models.primary] : []
      action = session ? ["resume", session] : []
      ["codex", "exec", "--json", "--sandbox", "workspace-write", "--add-dir", ".git",
       *home.hook_flags, *flags, *action, "-"]
    end
  end
end
