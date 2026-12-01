module JezEval
  # One check's judgment of one run.
  Verdict = Data.define(:check, :passed, :detail) do
    def category
      label = check.delete_prefix("initial ")
      return "diagnostic" if label == "quality gate"
      return "correctness" if label.include?("hidden tests") || ["project tests pass", "completed"].include?(label)

      "process"
    end

    def to_h = super.merge(category:)

    def self.pass(check, detail = "") = new(check:, passed: true, detail:)
    def self.failure(check, detail) = new(check:, passed: false, detail:)
  end
end
