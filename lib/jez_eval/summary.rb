module JezEval
  # The outcomes of one fixture under one condition.
  class Cohort
    def initialize(outcomes)
      @outcomes = outcomes
    end

    def heading
      run = @outcomes.first.run
      "#{run.fixture.name}  #{run.condition.name}  (#{@outcomes.size} runs, #{format("$%.2f", cost)})"
    end

    # Each check's name with how many runs it passed.
    def tallies
      verdicts.keys.to_h do |check|
        [check, "#{passes(check)}/#{@outcomes.size} [#{verdicts.fetch(check).first.category}]"]
      end
    end

    private

    def cost = @outcomes.sum { |outcome| outcome.run.cost }

    def verdicts = @verdicts ||= @outcomes.flat_map(&:verdicts).group_by(&:check)

    def passes(check) = verdicts.fetch(check).count(&:passed)
  end

  # How often each check passed, per fixture and condition, across a batch of outcomes.
  class Summary
    def initialize(outcomes)
      @cohorts = outcomes.group_by(&:cohort).values.map { |group| Cohort.new(group) }
    end

    def to_s = @cohorts.map { |cohort| section(cohort) }.join("\n")

    private

    def section(cohort)
      tallies = cohort.tallies
      width = tallies.keys.map(&:length).max.to_i
      [cohort.heading, *tallies.map { |check, tally| "  #{check.ljust(width)}  #{tally}" }, ""].join("\n")
    end
  end
end
