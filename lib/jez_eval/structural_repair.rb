require_relative "../jez/verification/guidance"

module JezEval
  # Combine signals about the same operation before suggesting an edit.
  class StructuralRepair
    COMPLEXITY = Jez::Verification::Guidance::COMPLEXITY
    STRUCTURE = Regexp.union(COMPLEXITY, /NestedIterators|RepeatedConditional|ControlParameter|DuplicateMethodCall/,
                             /DataClump|FeatureEnvy|TooManyInstanceVariables|InstanceVariableAssumption/)

    # One change can address several measures on the same method.
    class Operation
      def initialize(targets, previous)
        @targets = targets
        @previous = previous
      end

      def priority = [repeated.empty? ? 1 : 0, -@targets.size]

      def description
        [address, advice, evidence, *details].join("\n")
      end

      private

      def repeated = @targets.select { |item| @previous.include?(item.key) }

      def address
        name = @targets.map(&:context).find { |owner| owner != "(file)" }
        [*@targets.map(&:location).uniq, name].compact.join(" ")
      end

      def measures = @targets.map(&:measure).uniq.join(", ")

      def evidence
        @targets.map { |item| signal(**item.to_h) }.uniq.join(", ")
      end

      def signal(message:, context:, **) = message.delete_prefix(context).strip

      def details
        @targets.reject { |item| COMPLEXITY.match?(item.measure) }.flat_map(&:details).uniq
      end

      def advice
        return iteration if measures.include?("NestedIterators")
        return ownership if measures.include?("TooManyInstanceVariables")
        return extraction if COMPLEXITY.match?(measures)

        repeated.first&.alternative || @targets.first.strategy
      end

      def iteration
        "Separate selection from mutation. Snapshot candidates in order, then extract processing of one item."
      end

      def ownership
        "Move one related state group and its mutations together. Update all readers and writers in the same edit."
      end

      def test_extraction
        return Jez::Verification::Guidance::TEST_SETUP if repeated.empty?

        "Split independent scenarios into focused tests with fresh setup. Preserve every assertion and call order."
      end

      def extraction
        return test_extraction if @targets.any? { |item| Jez::Verification::Guidance.test_complexity?(**item.to_h) }

        recurring = repeated.find { |item| COMPLEXITY.match?(item.measure) }
        if measures.include?("DuplicateMethodCall")
          return "Extract the branch using the repeated read. Pass its value once and preserve the write and return."
        end
        return recurring.alternative if recurring

        "Extract a cohesive calculation or one complete branch into a private method. Preserve its result and effects."
      end
    end

    def initialize(targets, previous)
      @targets = targets
      @previous = previous
    end

    def actions
      groups = @targets.group_by { |item| owner(item.context, item.position) }
      operations = groups.values.map { |items| Operation.new(items, @previous) }
      operations.sort_by(&:priority).map(&:description)
    end

    private

    def owner(context, position)
      path, = position
      return [path, context] unless context == "(file)"

      names = locations.fetch(position, []).map(&:context).uniq
      case names
      in [name] then [path, name]
      else position
      end
    end

    def locations
      @locations ||= @targets.select { |item| item.context.include?("#") && item.position.last }
                             .group_by(&:position)
    end
  end
end
