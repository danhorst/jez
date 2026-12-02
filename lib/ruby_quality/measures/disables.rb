require "ripper"

module RubyQuality
  module Measures
    # Baseline both the named cops and the number of lines their directives cover.
    # Strings are ignored; existing exemptions may remain but may not broaden.
    class Disables
      DIRECTIVE = /\A#\s*rubocop:(disable|todo|enable)\s+(.+)/

      # Counts directives and tracks their per-line coverage in source order.
      class Coverage
        attr_reader :totals

        def initialize
          @totals = Hash.new(0)
          @active = Set.new
        end

        def count(line, directive)
          covered = @active.dup
          case directive&.action
          when "enable" then enable(directive.cops)
          when "disable", "todo" then covered.merge(disable(line, directive))
          end
          covered.each { |cop| @totals[[cop, "lines"]] += 1 }
        end

        private

        def enable(cops)
          cops.include?("all") ? @active.clear : @active.subtract(cops)
        end

        def disable(line, directive)
          cops = directive.cops
          cops.each { |cop| @totals[[cop, "directives"]] += 1 }
          @active.merge(cops) if directive.standalone?(line)
          cops
        end
      end

      # A comment's action, named cops, and location on its source line.
      Directive = Data.define(:action, :cops, :column) do
        def standalone?(line) = line[0...column].strip.empty?
      end

      def baselined? = true

      def observe(sources)
        sources.flat_map do |source|
          counts(source.content).map do |(cop, kind), count|
            Observation.new(path: source.path, context: FILE_CONTEXT,
                            measure: "rubocop disables #{cop} #{kind}", value: count)
          end
        end
      end

      private

      def counts(content)
        by_line = directives(content)
        coverage = Coverage.new
        content.each_line.with_index(1) do |line, number|
          coverage.count(line, by_line[number])
        end
        coverage.totals
      end

      def directives(content)
        Ripper.lex(content).filter_map do |(line, column), type, text, _state|
          directive = parse_directive(text, column) if type == :on_comment
          [line, directive] if directive
        end.to_h
      end

      def parse_directive(text, column)
        if (match = DIRECTIVE.match(text))
          cops = match[2].split(/\s+--/, 2).first.split(/[\s,]+/)
          Directive.new(action: match[1], cops:, column:)
        end
      end
    end
  end
end
