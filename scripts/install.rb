#!/usr/bin/env ruby

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "optparse"
require "shellwords"
require "jez/harness"

MESSAGES = { added: "added", updated: "updated", unchanged: "already configured" }.freeze

hook = File.realpath(File.expand_path("../hooks/ruby-ratchet", __dir__))
selected = {}
parser = OptionParser.new("usage: bin/install [--claude [SETTINGS]] [--codex [HOOKS]]")
Jez::Harness.all.each do |harness|
  description = "Add the ratchet hook to #{harness.name} (default #{harness.hooks_path})"
  parser.on("--#{harness.name} [PATH]", description) do |path|
    selected[harness] = path || harness.hooks_path
  end
end

begin
  parser.parse!(ARGV)
  puts "No harness selected; installed the toolchain only. #{parser.banner}" if selected.empty?
  selected.each do |harness, path|
    relative = ".#{harness.name}/skills/jez/hooks/ruby-ratchet"
    command = if File.identical?(File.join(Dir.home, relative), hook)
                harness.name == "claude" ? "~/#{relative}" : %("$HOME/#{relative}")
              else
                Shellwords.escape(hook)
              end
    status = harness.hooks_file(path).install_hook(command)
    puts "#{harness.name} ratchet hook #{MESSAGES.fetch(status)} in #{path}"
    puts "  #{harness.follow_up}" if harness.follow_up && status != :unchanged
  end
rescue OptionParser::ParseError, JSON::ParserError, SystemCallError => error
  warn "jez install: #{error.message}"
  exit 1
end
