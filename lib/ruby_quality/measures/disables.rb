require "ripper"
require "set"

module RubyQuality
  module Measures
    # Baseline both the named cops and the number of lines their directives cover.
    # Strings are ignored; existing exemptions may remain but may not broaden.
    class Disables
      DIRECTIVE = /\A#\s*rubocop:(disable|todo|enable)\s+(.+)/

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
        totals = Hash.new(0)
        active = Set.new
        comments = Ripper.lex(content).select { |token| token[1] == :on_comment }
                         .to_h { |position, _type, text, _state| [position.first, [position.last, text]] }
        content.lines.each_with_index do |line, index|
          covered = active.dup
          if (comment = comments[index + 1]) && (match = DIRECTIVE.match(comment.last))
            cops = match[2].split(/\s+--/, 2).first.split(/[\s,]+/)
            standalone = line[0...comment.first].strip.empty?
            apply(match[1], cops, active, covered, totals, standalone:)
          end
          covered.each { |cop| totals[[cop, "lines"]] += 1 }
        end
        totals
      end

      def apply(action, cops, active, covered, totals, standalone:)
        if action == "enable"
          cops.include?("all") ? active.clear : active.subtract(cops)
        else
          cops.each { |cop| totals[[cop, "directives"]] += 1 }
          covered.merge(cops)
          active.merge(cops) if standalone
        end
      end
    end
  end
end
