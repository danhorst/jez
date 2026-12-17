require "json"

module JezEval
  # Disjoint counts shared by the two drivers. Cache writes are new input.
  TokenCounts = Data.define(:uncached_input, :cached_input, :output) do
    def self.reported?(phase)
      phase.usage.values_at(*phase.class::REQUIRED_USAGE).all?(Integer)
    end

    def self.from(usage)
      input = usage.fetch("input_tokens")
      output = usage.fetch("output_tokens")
      if usage.key?("cached_input_tokens")
        cached = usage.fetch("cached_input_tokens")
        new(input - cached, cached, output)
      else
        new(input + usage.fetch("cache_creation_input_tokens", 0), usage.fetch("cache_read_input_tokens", 0), output)
      end
    end
  end

  # One agent phase as Claude Code's stream-json output recorded it.
  class Transcript
    TOKEN_FIELDS = %w[input_tokens cache_creation_input_tokens cache_read_input_tokens output_tokens].freeze

    REQUIRED_USAGE = %w[input_tokens output_tokens].freeze

    attr_reader :path

    def initialize(path)
      @path = path
      @events = File.readlines(path).filter_map { |line| parse(line) }
    end

    def session_id = @events.filter_map { |event| event["session_id"] }.first

    # Everything the agent said, including its final result.
    def text = [*blocks("text").map { |block| block["text"] }, result["result"]].compact.join("\n")

    # The skills the agent loaded through the Skill tool.
    def skills
      blocks("tool_use").select { |block| block["name"] == "Skill" }.map { |block| block.dig("input", "skill") }
    end

    def models
      reported = @events.filter_map { |event| event.dig("message", "model") if event["type"] == "assistant" }
      reported |= result.fetch("modelUsage", {}).keys
      return reported unless reported.empty?

      @events.filter_map { |event| event["model"] if event["subtype"] == "init" }.uniq
    end

    def cost = result.fetch("total_cost_usd", 0.0)

    def usage = result.fetch("usage", {}).slice(*TOKEN_FIELDS)

    def accumulate_usage(total)
      total.merge(usage) { |_key, previous, current| previous + current }
    end

    def outcome
      subtype = result.fetch("subtype", "no result")
      subtype == "success" && result["is_error"] ? "error" : subtype
    end

    private

    def parse(line)
      JSON.parse(line)
    rescue JSON::ParserError
      nil
    end

    def result = @events.reverse.find { |event| event["type"] == "result" } || {}

    def blocks(type)
      @events.select { |event| event["type"] == "assistant" }
             .flat_map { |event| event.dig("message", "content") || [] }
             .select { |block| block["type"] == type }
    end
  end
end
