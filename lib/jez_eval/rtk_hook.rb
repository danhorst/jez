require "fileutils"
require "json"
require "shellwords"

module JezEval
  # Probe the selected driver's hook once per batch, then merge it into each trial.
  class RtkHook
    def self.detect(shell, driver)
      executable = find_executable
      return unless executable

      hook = [executable, "hook", driver]
      new(Shellwords.join(hook)) if shell.run(*hook, "--help", chdir: Dir.pwd).success?
    rescue ToolError
      nil
    end

    def self.find_executable
      ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).lazy.filter_map do |directory|
        path = File.expand_path("rtk", directory)
        path if File.file?(path) && File.executable?(path)
      end.first
    end
    private_class_method :find_executable

    def initialize(command)
      @command = command
    end

    def executable = Shellwords.split(@command).first

    def install(path)
      FileUtils.mkdir_p(File.dirname(path))
      settings = File.file?(path) ? JSON.parse(File.read(path)) : {}
      merge_hook(settings)
      File.write(path, JSON.pretty_generate(settings))
    end

    private

    def merge_hook(settings)
      hooks = settings["hooks"] ||= {}
      groups = hooks["PreToolUse"] ||= []
      groups << entry unless groups.include?(entry)
    end

    def entry
      { "matcher" => "Bash", "hooks" => [{ "type" => "command", "command" => @command }] }
    end
  end
end
