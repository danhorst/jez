require "ruby_quality/errors"
require "ruby_quality/shell"
require "jez_eval/verdict"
require "jez_eval/fixture"
require "jez_eval/suite"
require "jez_eval/workspace"
require "jez_eval/transcript"
require "jez_eval/run"
require "jez_eval/conditions"
require "jez_eval/checks"
require "jez_eval/scorecard"
require "jez_eval/follow_up"
require "jez_eval/runner"
require "jez_eval/summary"
require "jez_eval/claude"
require "jez_eval/options"
require "jez_eval/cli"

# Runs jez against fixture repositories through a headless agent and scores each run mechanically.
module JezEval
  Shell = RubyQuality::Shell
  Error = RubyQuality::Error
  UsageError = RubyQuality::UsageError
  ToolError = RubyQuality::ToolError
end
