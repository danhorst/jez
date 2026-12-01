require "fileutils"
require "optparse"

module Jez
  # Installs the bundled skill into the user locations for the selected agents.
  class Installer
    Target = Data.define(:label, :vercel_id, :commands, :config_dirs, :skills_dir)

    TARGETS = {
      claude: Target.new("Claude Code", "claude-code", %w[claude], %w[.claude], ".claude/skills"),
      codex: Target.new("Codex", "codex", %w[codex], %w[.codex], ".agents/skills"),
      antigravity: Target.new("Antigravity", "antigravity", %w[agy antigravity],
                              %w[.gemini/antigravity-cli .gemini/antigravity], ".gemini/config/skills")
    }.freeze

    def initialize
      @home = Dir.home
      @required_files = ["SKILL.md", *Dir.glob("references/**/*.md", base: ROOT)]
    end

    def run(argv)
      options = parse(argv)
      names = TARGETS.keys & options.keys
      names = detected_targets if names.empty?
      return fail_with("No supported agent detected. Pass --claude, --codex, or --antigravity.") if names.empty?

      install(names, dry_run: options[:"dry-run"])
    rescue OptionParser::ParseError => error
      fail_with(error.message, status: 2)
    rescue SystemCallError => error
      fail_with(error.message)
    end

    private

    def parse(argv)
      flags = {}
      banner = "Usage: jez install [--claude] [--codex] [--antigravity] [--dry-run]\n" \
               "Without agent flags, install for detected agents."
      parser = OptionParser.new(banner) do |options|
        TARGETS.each { |name, target| options.on("--#{name}", "Install for #{target.label}") }
        options.on("--dry-run", "Preview without installing")
      end
      parser.parse!(argv, into: flags)
      raise OptionParser::InvalidArgument, argv.join(" ") unless argv.empty?

      flags
    end

    def install(names, dry_run:)
      installed, pending = names.partition { |name| installed?(destination(name)) }
      installed.each { |name| puts "Jez is already installed for #{name} at #{destination(name)}." }
      return 0 if pending.empty?

      skills_cli = executable("skills")
      conflict = conflicting_path(pending, skills_cli:)
      return fail_with("Refusing to overwrite existing data at #{conflict}.") if conflict

      return preview(pending, skills_cli:) if dry_run

      skills_cli ? install_with_vercel(skills_cli, pending) : install_directly(pending)
    end

    def install_directly(names)
      names.each do |name|
        path = destination(name)
        FileUtils.mkdir_p(File.dirname(path))
        File.symlink(ROOT, path)
        puts "Installed Jez for #{name} at #{path}."
      end
      0
    end

    def conflicting_path(names, skills_cli:)
      paths = names.map { |name| destination(name) }
      # Vercel may use this directory as its shared store for other agents.
      paths << destination(:codex) if skills_cli
      paths.find { |path| (File.exist?(path) || File.symlink?(path)) && !installed?(path) }
    end

    def preview(names, skills_cli:)
      if skills_cli
        puts "Would install Jez with Vercel skills for #{names.join(", ")}."
      else
        names.each { |name| puts "Would install Jez for #{name} at #{destination(name)}." }
      end
      0
    end

    def install_with_vercel(skills_cli, names)
      agents = names.map { |name| TARGETS.fetch(name).vercel_id }
      puts "Installing Jez with Vercel skills for #{names.join(", ")}."
      $stdout.flush
      return 0 if system(skills_cli, "add", ROOT, "--global", "--skill", "jez", "--agent", *agents, "--yes")

      fail_with("Vercel skills installation failed.")
    end

    def detected_targets
      TARGETS.keys.select do |name|
        target = TARGETS.fetch(name)
        target.commands.any? { |command| executable(command) } ||
          target.config_dirs.any? { |path| File.directory?(File.join(@home, path)) }
      end
    end

    def executable(name)
      ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).filter_map do |directory|
        path = File.expand_path(name, directory)
        path if File.file?(path) && File.executable?(path)
      end.first
    end

    def destination(name)
      File.join(@home, TARGETS.fetch(name).skills_dir, "jez")
    end

    def installed?(path)
      @required_files.all? do |relative|
        installed = File.join(path, relative)
        File.file?(installed) && FileUtils.compare_file(installed, File.join(ROOT, relative))
      end
    end

    def fail_with(message, status: 1)
      warn "jez install: #{message}"
      status
    end
  end
end
