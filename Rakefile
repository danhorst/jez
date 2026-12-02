require "bundler/gem_tasks"

require "rake/testtask"
require_relative "lib/jez/version"

Rake::TestTask.new(:test) do |task|
  task.libs << "lib"
  task.test_files = FileList["tests/test_*.rb"]
  task.warning = true
end

desc "Run Jez's strict quality check on its implementation and tests"
task :check do
  sh "./exe/jez", "check", "--strict", "lib", "tests", "scripts", "Gemfile", "Rakefile"
end

namespace :lint do
  desc "Check Markdown with md-tools"
  task :markdown do
    sh "./bin/md-lint"
  end
end

namespace :release do
  task :changelog do
    heading = /^## \[#{Regexp.escape(Jez::VERSION)}\](?: - .+)?$/
    unless File.foreach("CHANGELOG.md").any? { |line| heading.match?(line) }
      abort "Add a ## [#{Jez::VERSION}] section to CHANGELOG.md before releasing."
    end
  end

  desc "Validate the changelog, check the checkout, and build the gem locally"
  task check: %w[release:changelog lint:markdown rake:check test build]
end

task "release:source_control_push" => "release:check"

task default: :test
