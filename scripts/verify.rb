$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "jez"
require "jez/check"
require "jez/verification"

status = Jez::Verification::Cli.new.run(ARGV)
exit Jez::Check::RUNNER_CODES.fetch(status)
