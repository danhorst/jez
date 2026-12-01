require "fileutils"
require "json"
require "shellwords"

module Jez
  # A coding agent's hooks file, edited so jez check runs after
  # each edit. Unrelated settings and hooks are left as they are, and the file is
  # replaced atomically through any symlink so a managed target stays managed.
  class HooksFile
    EVENT = "PostToolUse".freeze
    HOOK_NAME = "ruby-ratchet".freeze
    TIMEOUT = 120

    def initialize(path, matcher:, handler_fields: {})
      @path = path
      @matcher = matcher
      @handler_fields = handler_fields
    end

    # Returns :added, :updated, or :unchanged.
    def install_hook(command)
      original = read
      settings = parse(original)
      status = remove_ratchet_hooks(settings) ? :updated : :added
      text = with_hook(settings, command)
      text == original ? :unchanged : save(text, status)
    end

    private

    def read = File.exist?(@path) ? File.read(@path) : ""

    def parse(text) = text.strip.empty? ? {} : JSON.parse(text)

    def with_hook(settings, command)
      groups(settings) << { "matcher" => @matcher, "hooks" => [hook(command)] }
      "#{JSON.pretty_generate(settings)}\n"
    end

    def groups(settings)
      (settings["hooks"] ||= {})[EVENT] ||= []
    end

    def hook(command) = { "type" => "command", "command" => command, "timeout" => TIMEOUT, **@handler_fields }

    # Drops any earlier ratchet hook, wherever it pointed, and any group it leaves empty.
    def remove_ratchet_hooks(settings)
      found = false
      groups(settings).each do |group|
        found = true if group.fetch("hooks", []).reject! { |entry| ratchet?(entry) }
      end
      groups(settings).reject! { |group| group.fetch("hooks", nil)&.empty? }
      found
    end

    def ratchet?(entry)
      command = entry.fetch("command", "")
      File.basename(Shellwords.split(command).first.to_s) == HOOK_NAME
    rescue ArgumentError
      false
    end

    def save(text, status)
      write(text)
      status
    end

    def write(text)
      target = File.exist?(@path) ? File.realpath(@path) : File.expand_path(@path)
      FileUtils.mkdir_p(File.dirname(target))
      temporary = "#{target}.#{Process.pid}.tmp"
      File.write(temporary, text, perm: permissions(target))
      File.rename(temporary, target)
    ensure
      FileUtils.rm_f(temporary) if temporary
    end

    def permissions(target) = File.exist?(target) ? File.stat(target).mode & 0o777 : 0o644
  end
end
