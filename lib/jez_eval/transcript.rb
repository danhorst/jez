require "json"

module JezEval
  # One agent phase as Claude Code's stream-json output recorded it.
  class Transcript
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

    def cost = result.fetch("total_cost_usd", 0.0)

    def outcome = result.fetch("subtype", "no result")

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
