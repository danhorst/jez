require "digest"
require "yaml"

module JezEval
  # Private cancellation variants run only in independent copies of the pinned extension.
  class HoldsFaults
    PLAN = File.expand_path("../../evals/faults/holds.yml", __dir__)
    OUTCOMES = { "passed" => "survived", "failed" => "detected", "errors" => "errors" }.freeze

    def initialize(suite)
      @suite = suite
      @digest = nil
    end

    def compare(source, reference)
      plan = YAML.safe_load_file(PLAN)
      @digest = plan.fetch("sha256")
      variants = plan.fetch("variants").transform_values { |edit| run(source, reference, edit) }
      { faults: variants }
    rescue StandardError => error
      { faults_unavailable: error.message }
    end

    def self.tally(rows)
      names = rows.flat_map { |row| row.fetch(:faults, {}).keys }.uniq
      names.to_h do |name|
        outcomes = rows.map { |row| row.dig(:faults, name, :outcome) || "unavailable" }
        [name, outcomes.tally]
      end
    end

    def self.summary(rows)
      groups = tally(rows).values
      return "" if groups.empty?

      detected = groups.sum { |group| group.fetch("detected", 0) }
      survived = groups.sum { |group| group.fetch("survived", 0) }

      ", #{detected} faults detected, #{survived} survived, " \
        "#{(groups.size * rows.size) - detected - survived} unresolved"
    end

    private

    def run(source, reference, edit)
      return { outcome: "unmeasured", control: reference[:status] } unless reference[:status] == "passed"

      result = @suite.measure(source) { |root| apply(File.join(root, "lib/holds.rb"), edit) }
      result.merge(outcome: OUTCOMES.fetch(result[:status], "unavailable"))
    rescue StandardError => error
      { outcome: "unavailable", detail: error.message }
    end

    def apply(path, edit)
      code = File.read(path)
      raise ToolError, "holds reference changed" unless Digest::SHA256.hexdigest(code) == @digest

      target = indent(edit.fetch("from"))
      raise ToolError, "expected one fault location" unless code.scan(target).one?

      File.write(path, code.sub(target) { indent(edit.fetch("to")) })
    end

    def indent(text) = text.gsub(/^(.+)/, '      \1')
  end
end
