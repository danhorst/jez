#!/usr/bin/env ruby

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "jez_eval"

exit JezEval::Cli.new.run(ARGV)
