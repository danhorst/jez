module JezEval
  # Exercise the submitted tree against examples written from the public request.
  # Only a permitted repair can expose examples. Grading remains independent.
  class PublicExamples
    # Failure feedback focuses on a working implementation before any structural edits.
    Feedback = Data.define(:status, :text) do
      def failed? = status == "failed"

      def apply(report)
        report.merge(examples: to_h, exit_code: exit_code(report[:exit_code]))
      end

      def exit_code(previous)
        return 2 if status == "unmeasured"

        failed? ? 1 : previous
      end

      def test_guidance
        return unless status == "passed"

        "Passing examples cover only some cases. Trace the failing setup call by call or recompute the amount " \
          "independently. Fix the implementation if it violates the contract. Split conflicting scenarios and " \
          "keep both assertions. Never copy the observed result."
      end

      def repair(test_failure)
        [
          "Make a minimal behavior fix now. Read the affected code, edit it and add a regression test.",
          test_failure, text,
          "Trace each failed operation through its state changes and return value. " \
          "Keep the current data model until the examples and project tests pass. Rerun the command above.",
          "Then stage your changes, run .git/hooks/pre-commit and address its findings one group at a time. " \
          "Recheck behavior after each edit. Keep all tests, thresholds and hooks intact. Commit separately once green."
        ].compact.join("\n")
      end
    end

    PATHS = { "initial" => %w[public_examples.rb],
              "follow_up" => %w[public_examples.rb follow-up/public_examples.rb] }.freeze

    def initialize(run, stage)
      @workspace = run.workspace
      @script = ".git/jez-#{stage}-examples.rb"
      @published = false
      @sources = sources(run.fixture.directory, PATHS.fetch(stage))
    end

    def publish
      return if @published || @sources.empty?

      File.open(File.join(@workspace.root, @script), "wx") { |file| file.write(source) }
      @published = true
    rescue SystemCallError => error
      raise ToolError, "cannot publish public examples: #{error.message}"
    end

    def verify(report)
      feedback(report.fetch(:tree))&.apply(report) || report
    end

    def feedback(tree)
      return if @sources.empty?

      result = @workspace.export(tree) { |directory| evaluate(directory) }
      summary(result)
    rescue SystemCallError, ToolError => error
      Feedback.new("unmeasured", "Public examples unmeasured. #{error.message[0, 300]}")
    end

    private

    def summary(result)
      status = result.success? ? "passed" : "failed"
      lines = ["Public examples #{status}.", "mise exec -- ruby -Ilib #{@script}", failures(result)]
      Feedback.new(status, lines.compact.join("\n"))
    end

    def sources(directory, paths)
      paths.map { |path| File.join(directory, path) }.select { |path| File.file?(path) }
    end

    def source = @sources.map { |path| File.read(path) }.join("\n")

    def evaluate(directory)
      Shell.new.run("mise", "exec", "--", "ruby", "-Ilib", "-", stdin: source,
                                                                env: Suite.trusting(directory), chdir: directory)
    end

    def failures(result)
      return if result.success?

      [result.stdout, result.stderr].join("\n").strip.scrub[0, 650]
    end
  end
end
