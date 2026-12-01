require_relative "jez/version"

# The directory agents can load as the Jez skill.
module Jez
  ROOT = File.expand_path("..", __dir__).freeze
end
