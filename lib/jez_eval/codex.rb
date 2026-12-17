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

    def prepare(rtk_hook)
      Dir.mkdir(@home, 0o700)
      install_ratchet if File.file?(ratchet)
      rtk_hook&.install(hooks)
      { agent: "codex", rtk: rtk_hook ? true : false }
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
    attr_reader :rtk_hook

    def initialize(model: nil, shell: Shell.new, rtk_hook: nil)
      @model = model
      @shell = shell
      @rtk_hook = rtk_hook
    end

    def prepare(workspace)
      CodexHome.new(workspace.root).prepare(@rtk_hook)
    end

    def converse(prompt, workspace:, transcript:, session: nil)
      root = workspace.root
      home = CodexHome.new(root)
      result = @shell.run(*command(home, session), stdin: prompt, chdir: root, env: home.environment)
      File.write(transcript, result.stdout)
      recorded = CodexTranscript.new(transcript, session:, exit_code: result.exit_code, sessions: home.sessions)
      raise ToolError, "codex recorded no thread: #{result.stderr.strip}" unless recorded.session_id

      recorded
    end

    private

    def command(home, session)
      flags = @model ? ["--model", @model] : []
      action = session ? ["resume", session] : []
      ["codex", "exec", "--json", "--sandbox", "workspace-write", "--add-dir", ".git",
       *home.hook_flags, *flags, *action, "-"]
    end
  end
end
