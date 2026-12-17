module Jez
  # Recommends a design mode and offers optional examples and planning prompts.
  class Decision
    HELP = "Usage: jez decide\nChoose a design mode, compare examples, or sketch a plan.".freeze

    # The recommendation, example, and planning prompts for one kind of change.
    class Mode < Data.define(:name, :label, :reason, :next_step, :example, :questions)
      BY_CHOICE = {
        "1" => [
          "Precise",
          "Fix a bug",
          "Preserve the caller’s interface while changing the result.",
          "Test the caller’s result. Isolate a new rule if it can change independently.",
          "The second reader is told they are first in line. Fix the position they receive.",
          {
            "Existing interface" => "Which interface should stay stable?",
            "Caller result" => "What result should the caller get?",
            "Rule owner" => "Where would a rule change land if the caller stayed the same?",
            "Verification" => "What test or command will check that result?"
          }.freeze
        ],
        "2" => [
          "Progressive",
          "Refactor existing code",
          "Change how the code is organized while preserving its behavior.",
          "Identify one caller and a behavior to check before and after the change.",
          "Adding a request and expiring one both use the same sorting rule. " \
          "Define it once and check that readers keep their order.",
          {
            "Scope" => "Which code do you plan to reorganize?",
            "Behavior to preserve" => "What behavior do callers depend on today?",
            "Verification" => "What test or command will check that behavior before and after?"
          }.freeze
        ],
        "3" => [
          "Pragmatic",
          "Build a new feature",
          "Agree on how it should work, then implement the simplest case.",
          "Write down the first thing someone should be able to do with the feature.",
          "Add a waiting list for a book. Start with two readers signing up and receiving positions 1 and 2.",
          {
            "Caller result" => "Who needs this capability, and what result do they need first?",
            "First case" => "What is the simplest case that delivers that result?",
            "Verification" => "How will you test that case from the caller’s perspective?"
          }.freeze
        ]
      }.transform_values { |attributes| new(*attributes) }.freeze

      def recommendation = ["", heading, "", next_step]
      def choice_details = [heading, reason]
      def example_details = [label, example]

      private

      def heading = "#{name} — #{label}"
    end

    MODES = Mode::BY_CHOICE

    def initialize(input: $stdin, output: $stdout)
      @input = input
      @output = output
    end

    def run
      mode = choose_mode
      @output.puts(*mode.recommendation)
      explore(mode)
      0
    rescue EOFError
      @output.puts "Decision session ended before the current step was complete."
      1
    end

    private

    def choose_mode
      show_choices
      loop do
        choice = read_choice("Enter 1, 2, or 3 to choose, or ? for examples.") || raise(EOFError)
        mode = MODES[choice]
        return mode if mode

        show_examples if choice == "?"
      end
    end

    def show_choices
      show_modes("What kind of change do you need?", &:choice_details)
    end

    def explore(mode)
      loop do
        case read_choice("\nEnter to finish · c to compare examples · p to sketch a plan").to_s
        when "" then return
        when "c" then show_examples
        when "p" then return print_plan(mode)
        end
      end
    end

    def show_examples
      show_modes("", "Examples using a library waiting list", &:example_details)
    end

    def show_modes(*heading)
      @output.puts(*heading, "")
      MODES.each do |number, mode|
        label, detail = yield mode
        @output.puts "  #{number}  #{label}", "     #{detail}"
      end
      @output.puts ""
    end

    def print_plan(mode)
      answers = mode.questions.transform_values { |question| ask(question) }
      @output.puts "", "Design plan (#{mode.name})"
      answers.each { |label, answer| @output.puts "#{label}: #{answer}" }
    end

    def ask(question)
      loop do
        answer = read_choice(question) || raise(EOFError)
        return answer unless answer.empty?

        @output.puts "Enter a response to continue."
      end
    end

    def read_choice(prompt)
      @output.puts prompt
      @output.flush
      @input.gets&.strip
    end
  end
end
