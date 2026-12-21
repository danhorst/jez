module JezEval
  # A public finding with edit strategies and a stable identity between retries.
  RepairTarget = Data.define(:path, :context, :measure, :message, :details)

  # Choose advice for new and recurring diagnostics.
  class RepairTarget
    DOCUMENT = "Describe the responsibility of each reported class or module above its declaration.".freeze
    STRATEGIES = {
      %r{IrresponsibleModule|Style/Documentation} => DOCUMENT,
      /DuplicateMethodCall/ =>
        "Reuse a local for repeated reads and write back the computed value once. Preserve calls that change state.",
      %r{flog|Metrics/|TooManyStatements} =>
        "Extract a cohesive calculation, formatting step or test setup. Reduce work in the named method.",
      /ControlParameter/ =>
        "Move the decision to the caller or use a lookup for a fixed mapping. Pass the selected value.",
      /DataClump/ =>
        "Keep public signatures. Pass a single value object to private helpers that always need the same fields.",
      /RepeatedConditional/ =>
        "Choose the branch once and extract the shared operation. Keep error cases and return values.",
      /InstanceVariableAssumption/ =>
        "Initialize state in the constructor. Check that every reader uses the same owner.",
      /FeatureEnvy|TooManyInstanceVariables/ =>
        "Keep related data and operations together behind the existing public interface.",
      %r{Indentation|Layout/} =>
        "Simplify the expression with a local variable or align arguments and closing delimiters.",
      /AmbiguousOperatorPrecedence/ =>
        "Parenthesize mixed operators to make the intended order explicit."
    }.freeze
    ALTERNATIVES = {
      %r{flog|Metrics/|TooManyStatements} =>
        "Move repeated formatting or fixture construction out of the caller. Compare the new score to the baseline.",
      /DuplicateMethodCall|DataClump|FeatureEnvy/ =>
        "Trace the repeated values to their owner. Compute once there and reuse the result.",
      /ControlParameter/ =>
        "Separate the branches into named operations and choose where the decision is already known.",
      %r{Layout/} =>
        "Replace nested calls with named intermediate results so the call fits on one line."
    }.freeze
    DEFAULT = "Apply the reported correction at the changed lines.".freeze

    # A method or file can remain over its limit after its line numbers and file digest change.
    def position = [path, details.first.to_s[/^lines? (\d+)/, 1]]

    def key = [path, context, measure, context == "(file)" ? position.last : nil]

    def advice(rules) = rules.find { |pattern, _| pattern.match?(measure) }&.last

    def strategy = advice(STRATEGIES) || DEFAULT

    def alternative = advice(ALTERNATIVES) || strategy

    def location
      lines = details.flat_map { |detail| detail.scan(/^lines? ([\d, -]+)/).flatten }
      numbers = lines.join(",").split(/, */).uniq
      numbers.empty? ? path : "#{path}:#{numbers.join(",")}"
    end

    def description
      return "#{location} #{context}" if strategy == DOCUMENT

      detail = details.last.to_s.sub(/^lines? [\d, -]+:?\s*/, "")
      [location, message, detail].reject(&:empty?).join(" ")
    end
  end
end
