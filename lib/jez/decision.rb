module Jez
  # Recommends a design mode and offers optional examples and planning prompts.
  class Decision
    HELP = "Usage: jez decide\nChoose a design mode, compare examples, or sketch a plan.".freeze

    Mode = Data.define(:name, :label, :reason, :next_step, :example, :questions)
    MODES = {
      "1" => Mode.new(
        name: "Precise",
        label: "Fix a bug",
        reason: "Change what an existing method does while keeping its interface the same.",
        next_step: "Write a test for the result the caller should get.",
        example: "The second reader is told they are first in line. Fix the position they receive.",
        questions: {
          "Existing interface" => "Which method or interface will you change?",
          "Caller result" => "What result should the caller get?",
          "Verification" => "What test or command will check that result?"
        }.freeze
      ),
      "2" => Mode.new(
        name: "Progressive",
        label: "Refactor existing code",
        reason: "Change how the code is organized while preserving its behavior.",
        next_step: "Identify one caller and a behavior to check before and after the change.",
        example: "Adding a request and expiring one both use the same sorting rule. Define it once and check that readers keep their order.",
        questions: {
          "Scope" => "Which code do you plan to reorganize?",
          "Behavior to preserve" => "What behavior do callers depend on today?",
          "Verification" => "What test or command will check that behavior before and after?"
        }.freeze
      ),
      "3" => Mode.new(
        name: "Pragmatic",
        label: "Build a new feature",
        reason: "Agree on how it should work, then implement the simplest case.",
        next_step: "Write down the first thing someone should be able to do with the feature.",
        example: "Add a waiting list for a book. Start with two readers signing up and receiving positions 1 and 2.",
        questions: {
          "Caller result" => "Who needs this capability, and what result do they need first?",
          "First case" => "What is the simplest case that delivers that result?",
          "Verification" => "How will you test that case from the caller’s perspective?"
        }.freeze
      )
    }.freeze

    def initialize(input: $stdin, output: $stdout)
      @input = input
      @output = output
    end

    def run
      mode = choose_mode
      show_recommendation(mode)
      explore(mode)
      0
    rescue EOFError
      @output.puts "Decision session ended before the current step was complete."
      1
    end

    private

    def choose_mode
      @output.puts "What kind of change do you need?", ""
      MODES.each do |number, mode|
        @output.puts "  #{number}  #{mode.name} — #{mode.label}", "     #{mode.reason}"
      end
      @output.puts ""
      loop do
        choice = read_choice("Enter 1, 2, or 3 to choose, or ? for examples.") || raise(EOFError)
        return MODES.fetch(choice) if MODES.key?(choice)

        show_examples if choice == "?"
      end
    end

    def show_recommendation(mode)
      @output.puts "", "#{mode.name} — #{mode.label}", "", mode.next_step
    end

    def explore(mode)
      loop do
        case read_choice("\nEnter to finish · c to compare examples · p to sketch a plan")
        when nil, "" then return
        when "c" then show_examples
        when "p" then return print_plan(mode)
        end
      end
    end

    def show_examples
      @output.puts "", "Examples using a library waiting list", ""
      MODES.each do |number, mode|
        @output.puts "  #{number}  #{mode.label}", "     #{mode.example}"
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
