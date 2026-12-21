require "fileutils"
require "optparse"
require_relative "verification/hook"

module Jez
  # Installs the bundled skill into the user locations for the selected agents.
  class Installer
    # Agent discovery, installation directory, and identifier for Vercel skills.
    Target = Data.define(:label, :vercel_id, :commands, :config_dirs, :skills_dir)

    # Links the skill directly when the Vercel CLI is unavailable.
    class SymlinkInstallation
      def initialize(destinations)
        @destinations = destinations
      end

      def paths = @destinations.values

      def preview
        @destinations.each { |name, path| puts "Would install Jez for #{name} at #{path}." }
        0
      end

      def install
        @destinations.each do |name, path|
          FileUtils.mkdir_p(File.dirname(path))
          File.symlink(ROOT, path)
          puts "Installed Jez for #{name} at #{path}."
        end
        0
      end
    end

    # Invokes the Vercel CLI and accounts for its shared store for other agents.
    class VercelInstallation
      def initialize(executable, destinations, shared_path)
        @executable = executable
        @destinations = destinations
        @shared_path = shared_path
      end

      def paths = @destinations.values + [@shared_path]

      def preview
        puts "Would install Jez with Vercel skills for #{names.join(", ")}."
        0
      end

      def install
        puts "Installing Jez with Vercel skills for #{names.join(", ")}."
        $stdout.flush
        return 0 if system(@executable, "add", ROOT, "--global", "--skill", "jez", "--agent", *agents, "--yes")

        warn "jez install: Vercel skills installation failed."
        1
      end

      private

      def names = @destinations.keys

      def agents = names.map { |name| TARGETS.fetch(name).vercel_id }
    end

    TARGETS = {
      claude: Target.new("Claude Code", "claude-code", %w[claude], %w[.claude], ".claude/skills"),
      codex: Target.new("Codex", "codex", %w[codex], %w[.codex], ".agents/skills"),
      antigravity: Target.new("Antigravity", "antigravity", %w[agy antigravity],
                              %w[.gemini/antigravity-cli .gemini/antigravity], ".gemini/config/skills")
    }.freeze

    BANNER = <<~HELP.chomp.freeze
      Usage: jez install [--claude] [--codex] [--antigravity] [--dry-run]
      Usage: jez install --git-hook [--dry-run]
      Without agent flags, install for detected agents.
    HELP

    # Installation cannot proceed with the selected agents or destination.
    class InstallError < StandardError; end
    private_constant :InstallError

    def initialize
      @home = Dir.home
      @required_files = ["SKILL.md", *Dir.glob("references/**/*.md", base: ROOT)]
    end

    def run(argv)
      options = parse(argv)
      return Verification::Hook.new(options).install if options[:"git-hook"]

      install_selected(options)
    rescue RubyQuality::Error, OptionParser::ParseError => error
      fail_with(error.message, status: 2)
    rescue SystemCallError, InstallError => error
      fail_with(error.message)
    end

    private

    def install_selected(options)
      installation = prepare_installation(selected_targets(options.keys))
      return 0 unless installation

      options[:"dry-run"] ? installation.preview : installation.install
    end

    def parse(argv)
      flags = {}
      option_parser.parse!(argv, into: flags)
      raise OptionParser::InvalidArgument, argv.join(" ") unless argv.empty?

      flags
    end

    def option_parser
      descriptions = TARGETS.map { |name, target| ["--#{name}", "Install for #{target.label}"] }
      descriptions << ["--git-hook", "Install staged verification in this repository only"]
      descriptions << ["--dry-run", "Preview without installing"]
      OptionParser.new(BANNER) { |parser| descriptions.each { |spec| parser.on(*spec) } }
    end

    def selected_targets(explicit_flags)
      names = TARGETS.keys & explicit_flags
      names = detected_targets if names.empty?
      return names unless names.empty?

      raise InstallError, "No supported agent detected. Pass --claude, --codex, or --antigravity."
    end

    def prepare_installation(names)
      pending = pending_destinations(names)
      return if pending.empty?

      installation = installation_for(pending)
      conflict = installation.paths.find { |path| conflicting_path?(path) }
      raise InstallError, "Refusing to overwrite existing data at #{conflict}." if conflict

      installation
    end

    def pending_destinations(names)
      destinations = names.to_h { |name| [name, destination(name)] }
      destinations.reject do |name, path|
        next false unless installed?(path)

        puts "Jez is already installed for #{name} at #{path}."
        true
      end
    end

    def installation_for(pending)
      skills_cli = executable("skills")
      return VercelInstallation.new(skills_cli, pending, destination(:codex)) if skills_cli

      SymlinkInstallation.new(pending)
    end

    def conflicting_path?(path) = (File.exist?(path) || File.symlink?(path)) && !installed?(path)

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

    def destination(name) = File.join(@home, TARGETS.fetch(name).skills_dir, "jez")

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
