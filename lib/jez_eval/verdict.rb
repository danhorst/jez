module JezEval
  # One check's judgment of one run.
  Verdict = Data.define(:check, :passed, :detail) do
    def category
      case check.delete_prefix("initial ")
      when "quality gate" then "diagnostic"
      when "project tests pass", "completed", /hidden tests/ then "correctness"
      else "process"
      end
    end

    def to_h = super.merge(category:)

    def as_initial = with(check: "initial #{check}")

    def self.pass(check, detail = "") = new(check:, passed: true, detail:)
    def self.failure(check, detail) = new(check:, passed: false, detail:)
  end
end
