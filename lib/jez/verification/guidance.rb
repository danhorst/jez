module Jez
  module Verification
    # Shared by the human-readable verifier and public repair prompts only.
    module Guidance
      TRACE = "Trace the failing setup call by call from the contract (state before → call → predicted result → " \
              "state after), or recompute the amount independently. Carry forward remaining owners and order. " \
              "Find the first divergence, fix the setup, expectation or implementation there and recheck later " \
              "predictions. Never copy the observed result.".freeze
      TEST_SETUP = "Extract a named setup helper. Keep the action and assertions visible in the test.".freeze
      RECHECK = "After each group, rerun tests, restage intended edits and rerun verification this turn.".freeze
      COMPLEXITY = %r{flog|Metrics/(?:AbcSize|MethodLength|CyclomaticComplexity|PerceivedComplexity)|TooManyStatements}

      def self.test_complexity?(path:, measure:, **)
        path.match?(%r{(?:\A|/)(?:test_[^/]+|[^/]+_(?:test|spec))\.rb\z}) && COMPLEXITY.match?(measure)
      end
    end
  end
end
