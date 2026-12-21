module JezEval
  # Include failed attempts in the work spent getting a successful result.
  class TokenSummary
    def initialize(outcomes)
      @counts = outcomes.map { |outcome| outcome.run.tokens }
      @successes = outcomes.count(&:successful?)
    end

    def to_s
      return "usage unavailable" unless @counts.all?

      fresh = @counts.sum(&:uncached_input)
      output = @counts.sum(&:output)
      "#{fresh} uncached input, #{@counts.sum(&:cached_input)} cached input, #{output} output#{rate(fresh + output)}"
    end

    private

    def rate(amount)
      return "" if @successes.zero?

      format(", %.1f uncached input + output per success", amount.fdiv(@successes))
    end
  end

  # The outcomes of one fixture under one condition.
  class Cohort
    def initialize(outcomes)
      @outcomes = outcomes
    end

    def heading
      run = @outcomes.first.run
      "#{@outcomes.first.agent}  #{run.fixture.name}  #{run.condition.name}  (#{@outcomes.size} runs, #{cost})"
    end

    def tallies
      rows = { "overall success" => "#{@outcomes.count(&:successful?)}/#{@outcomes.size}",
               "tokens" => TokenSummary.new(@outcomes).to_s }
      rows["follow-up success"] = follow_up_success if staged?
      groups.each do |(stage, check), results|
        label = staged? && stage == "initial" ? "initial #{check}" : check
        rows[label] = tally(results)
      end
      rows.merge(observations)
    end

    private

    def observations
      stages = @outcomes.flat_map(&:observations).group_by { |row| row[:stage] }
      stages.to_h do |stage, rows|
        commits = rows.map { |item| item.fetch(:committed, {}) }
        ["#{stage} committed tests", TestSummary.new(commits, stage).to_s]
      end
    end

    def staged? = @outcomes.first.run.fixture.follow_up?

    def cost
      amounts = @outcomes.map { |outcome| outcome.run.cost }
      amounts.include?(nil) ? "cost unavailable" : format("$%.2f", amounts.sum)
    end

    def groups = @outcomes.flat_map(&:verdicts).group_by(&:key)

    def follow_up_success
      eligible = @outcomes.count(&:follow_up_evaluated?)
      "#{@outcomes.count(&:successful?)}/#{eligible} eligible, #{@outcomes.size - eligible} not run"
    end

    def tally(results)
      counts = results.map(&:status).tally
      missing = counts.fetch("unmeasured", 0)
      parts = ["#{counts.fetch("passed", 0)}/#{results.size - missing}"]
      parts << "#{counts.fetch("findings")} with findings" if counts.key?("findings")
      parts << "#{missing} unmeasured" if missing.positive?
      "#{parts.join(", ")} [#{results.first.category}]"
    end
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
