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
      ["  #{finding}", *finding.observation.details.first(DETAILS_SHOWN).map { |detail| "    #{detail}" }]
    end

    def plural(count, noun) = "#{count} #{noun}#{"s" unless count == 1}"
  end
end
