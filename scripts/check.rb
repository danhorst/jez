$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require_relative "../lib/jez/check"
require "ruby_quality"

status = RubyQuality::Cli.new.run(ARGV)
exit Jez::Check::RUNNER_CODES.fetch(status)
