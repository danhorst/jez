module JezEval
  # A check keeps its identity across stages. Only measured outcomes have a boolean result.
  Verdict = Data.define(:check, :category, :stage, :status, :detail) do
    def self.pass(check, detail = "", category: "process") = new(check, category, "initial", "passed", detail)
    def self.failure(check, detail, category: "process") = new(check, category, "initial", "failed", detail)
    def self.unmeasured(check, detail) = new(check, "process", "initial", "unmeasured", detail)

    def self.diagnostic(check, status, detail)
      new(check, "diagnostic", "initial", status, detail)
    end

    def key = [stage, check]

    def passed = status == "unmeasured" ? nil : status == "passed"

    def to_h = super.merge(passed:)
  end
end
