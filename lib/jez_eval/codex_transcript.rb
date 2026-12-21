require "forwardable"
require "json"

module JezEval
  # One codex exec --json invocation. A resumed phase can inherit its thread ID.
  class CodexTranscript
    # A snapshot of the thread before the next resume can change its model.
    ThreadInfo = Data.define(:session_id, :models, :requested_model)

    EMPTY_COMMAND = %r{\A\s*(?:(?:/[^\s]+/)?(?:ba|z)?sh -l?c (?:'\s*'|"\s*"))?\s*\z}
    REQUIRED_USAGE = %w[input_tokens cached_input_tokens output_tokens].freeze

    attr_reader :path

    extend Forwardable

    def_delegators :@thread, :session_id, :requested_model, :models

    def initialize(path, session:, exit_code:, sessions: nil, requested_model: nil)
      @path = path
      @events = File.readlines(path, encoding: "UTF-8").filter_map { |line| event(line) }
      id = last("thread.started")["thread_id"] || session
      @exit_code = exit_code
      @thread = ThreadInfo.new(id, observed_models(sessions, id), requested_model)
    end

    def text = @events.filter_map { |record| message(record) }.join("\n")

    # The CLI reports neither dollar cost nor authoritative skill activation.
    def cost = nil

    def skills = nil

    def usage = last("turn.completed").fetch("usage", {}).select { |_field, value| value.is_a?(Numeric) }

    # Resuming a thread reports its cumulative usage, including earlier turns.
    def accumulate_usage(total) = total.merge(usage)

    # A successful shell exit can conceal an empty invocation. Ignore prose and tool output.
    def empty_command?
      @events.reverse_each do |record|
        type, item = record.values_at("type", "item")
        next unless type == "item.completed" && item

        kind, command = item.values_at("type", "command")
        case kind
        when "file_change" then return false
        when "command_execution" then return EMPTY_COMMAND.match?(command)
        end
      end
      false
    end

    def outcome
      return "error" unless @exit_code&.zero?

      case last("turn.completed", "turn.failed", "turn.started")["type"]
      when "turn.completed" then "success"
      when "turn.failed" then "error"
      else "no result"
      end
    end

    private

    def observed_models(sessions, id)
      reported = @events.filter_map { |record| record["model"] if record["type"].to_s.start_with?("thread.", "turn.") }
      reported.empty? ? Array(rollout_model(sessions, id)) : reported.uniq
    end

    def rollout_model(sessions, id)
      return unless sessions && id.to_s.match?(/\A[\w-]+\z/)

      file = Dir.glob("**/rollout-*-#{id}.jsonl", base: sessions).first
      last_context_model(File.join(sessions, file)) if file
    rescue SystemCallError
      nil
    end

    def last_context_model(file)
      model = nil
      File.foreach(file, encoding: "UTF-8") do |line|
        record = event(line)
        model = record.dig("payload", "model") if record&.fetch("type", nil) == "turn_context"
      end
      model
    end

    def message(record)
      return unless record["type"] == "item.completed"

      item = record.fetch("item", {})
      item["text"] if item["type"] == "agent_message"
    end

    def last(*types) = @events.reverse_each.find { |record| types.include?(record["type"]) } || {}

    def event(line)
      record = JSON.parse(line)
      record if record.is_a?(Hash)
    rescue JSON::ParserError
      nil
    end
  end
end
