require_relative "public_examples"
require_relative "repair_target"
require_relative "structural_repair"

module JezEval
  # Group public diagnostics by the edit that can address them.
  class RepairPlan
    EMPTY_COMMAND = "Your last shell command was empty. Use the apply_patch tool directly for one small edit. " \
                    "Check the changed lines with git diff HEAD or read back a new file. " \
                    "If unchanged, reread the target and retry with a smaller patch this turn.".freeze

    def self.edit_hint(turn)
      EMPTY_COMMAND if turn.is_a?(CodexTranscript) && turn.empty_command?
    end

    def initialize
      @previous = []
    end

    # Route only the current attempt, using the same public evidence as the prompt.
    Request = Data.define(:prompt, :structural)

    def prompt(**report) = request(**report).prompt

    def request(tests:, diagnostics:, examples: nil, hint: nil, **)
      examples = PublicExamples::Feedback.new(**examples) if examples
      targets = diagnostics.flat_map { |scope| outstanding(scope) }
      eligible = tests[:status] == "passed" && examples&.status == "passed"
      structural = eligible && targets.any? { |item| StructuralRepair::STRUCTURE.match?(item.measure) }
      Request.new(compact([hint, message(tests, examples, targets)]), structural)
    end

    private

    def message(tests, examples, targets)
      previous = @previous
      @previous = targets.map(&:key)
      return examples.repair(test_failure(tests)) if examples&.failed?

      [instructions, test_failure(tests, examples&.test_guidance), examples&.text, *actions(targets, previous)]
    end

    def outstanding(scope)
      scope.fetch(:findings, []).filter_map do |item|
        RepairTarget.new(**item.slice(*RepairTarget.members)) unless item[:exception]
      end
    end

    def instructions
      "Edit the current files directly, including staged additions. Fix behavior failures first. " \
        "Start with the first operation. Make one small edit, rerun public examples and mise exec -- rake test. " \
        "Repair any regression immediately before moving on. Preserve APIs, assertions, thresholds and hooks. " \
        "For ratchet, check the diff and fix new occurrences. Stage intended files and run .git/hooks/pre-commit. " \
        "Continue through the remaining findings this turn. Commit separately after success."
    end

    def test_failure(tests, advice = nil)
      return if tests[:status] == "passed"

      ["Public tests failed. Derive expectations from the contract.", advice,
       tests[:detail].to_s[0, 650]].compact.join("\n")
    end

    def actions(targets, previous)
      structural, other = targets.uniq.partition { |item| StructuralRepair::STRUCTURE.match?(item.measure) }
      edits = StructuralRepair.new(structural, previous).actions
      repeated, fresh = other.partition { |item| previous.include?(item.key) }
      retry_hint = "Still failing after your edit. Change approach." if repeated.any?
      [*edits, retry_hint, *groups(repeated, &:alternative), *groups(fresh, &:strategy)]
    end

    def groups(targets, &)
      targets.group_by(&).flat_map do |strategy, items|
        [strategy, *items.map(&:description).uniq]
      end
    end

    def compact(lines)
      text = lines.flatten.compact.join("\n")
      return text if text.length <= 3000

      "#{text[0, 2930].rpartition("\n").first}\nMore findings remain. Recheck all groups before committing."
    end
  end
end
