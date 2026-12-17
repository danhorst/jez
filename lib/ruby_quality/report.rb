module RubyQuality
  # Renders a check result as a compact delta: one line per finding, grouped by
  # file, with at most a few details each so the output stays readable in context.
  class Report
    DETAILS_SHOWN = 3

    def initialize(result)
      @result = result
    end

    def to_s
      findings = @result.findings
      body = findings.group_by { |finding| finding.observation.path }.flat_map { |path, group| section(path, group) }
      [headline(findings.size), *body].join("\n") << "\n"
    end

    private

    def headline(count)
      command = @result.gate == "strict" ? "jez check --strict" : "jez check"
      summary = "#{command} against #{@result.base}, #{plural(@result.paths.size, "file")}"
      @result.passed? ? "#{summary}: no findings" : "#{summary}: #{plural(count, "finding")}"
    end

    def section(path, findings)
      [path, *findings.flat_map { |finding| lines(finding) }]
    end

    def lines(finding)
      sample = finding.observation.details.first(DETAILS_SHOWN)
      ["  #{finding}", *compact(sample).map { |detail| "    #{detail}" }]
    end

    # Share the message when several sampled offenses differ only by line.
    def compact(sample)
      sample.group_by { |detail| detail.sub(/\Aline \d+: /, "") }.map do |message, group|
        next group.first if group.one?

        locations = group.filter_map { |detail| detail[/\Aline (\d+): /, 1] }
        locations.empty? ? message : "lines #{locations.join(", ")}: #{message}"
      end
    end

    def plural(count, noun) = "#{count} #{noun}#{"s" unless count == 1}"
  end
end
