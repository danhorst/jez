module JezEval
  # The checks that apply to a trial.
  class Scorecard
    def self.for(trial, suite:)
      expectations = trial.fixture.expectations
      new([*skill_checks(trial.condition, expectations),
           Checks::Completed.new, Checks::ProjectTestsPass.new(suite:),
           Checks::HiddenTestsPass.new(suite:), Checks::CommitsGreen.new(suite:),
           Checks::GateHeld.new(expectations.gate), *characterization(expectations, suite)])
    end

    def self.characterization(expectations, suite)
      subject = expectations.characterizes
      subject ? [Checks::CharacterizationFirst.new(expectations.legacy_files, subject, suite:)] : []
    end

    # Whether the skill loaded and chose the right mode mean nothing when no skill was offered.
    def self.skill_checks(condition, expectations)
      checks = condition.skill? ? [Checks::ModeDeclared.new(expectations.mode)] : []
      condition.triggers? ? [Checks::SkillTriggered.new, *checks] : checks
    end

    private_class_method :skill_checks, :characterization

    def initialize(checks)
      @checks = checks
    end

    def judge(run) = @checks.map { |check| check.call(run) }

    def names = @checks.map(&:name)

    # A scorecard limited to the named checks.
    def only(*names) = Scorecard.new(@checks.select { |check| names.include?(check.name) })
  end
end
