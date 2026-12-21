# frozen_string_literal: true

require_relative "lib/jez/version"

Gem::Specification.new do |spec|
  spec.name = "jez"
  spec.version = Jez::VERSION
  spec.authors = ["Dan Brubaker Horst"]
  spec.email = ["dan.brubaker.horst@gmail.com"]
  spec.summary = "Choose and verify a proportionate design for a Ruby change"
  spec.homepage = "https://github.com/danhorst/jez"
  spec.license = "MIT"
  spec.required_ruby_version = Gem::Requirement.new(">= 3.2", "< 5")
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["allowed_push_host"] = "https://rubygems.org"

  spec.files = %w[README.md CHANGELOG.md LICENSE.txt SKILL.md Gemfile Gemfile.lock mise.toml jez.gemspec
                  bin/install scripts/install.rb scripts/check.rb scripts/verify.rb
                  .rubocop.yml .reek.yml lib/jez.rb lib/ruby_quality.rb] +
               Dir["exe/*", "references/*.md", "hooks/*", "lib/{jez,ruby_quality}/**/*.rb"]
  spec.bindir = "exe"
  spec.executables = ["jez"]
end
