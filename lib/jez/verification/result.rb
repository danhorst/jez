module Jez
  module Verification
    # A failed required check and an unavailable tool both block acceptance.
    class Result
      def initialize(snapshot, policy)
        @snapshot = snapshot
        @policy = policy
        @tests = {}
        @diagnostics = []
      end

      def run
        @tests = @snapshot.export { |checkout| test_result(**checkout.tests(@policy.command).to_h) }
        @diagnostics = @snapshot.export { |checkout| Diagnostics.new(@snapshot, @policy, checkout.root).run(checkout) }
        report
      end

      private

      def test_result(stdout:, stderr:, exit_code:)
        return { status: "passed" } if exit_code&.zero?

        status = unavailable?(exit_code, stderr) ? "unmeasured" : "failed"
        { status:, exit_code:, detail: failure(stdout, stderr) }
      end

      def unavailable?(code, stderr)
        [126, 127, nil].include?(code) || stderr.match?(/^mise ERROR /)
      end

      def failure(stdout, stderr)
        detail = [tail(stdout), tail(stderr)].join("\n").strip
        detail[-3000..] || detail
      end

      def tail(text) = text.scrub.lines.last(16).join.strip

      def report
        { tree: @snapshot.tree, base: @snapshot.base, tests: @tests, diagnostics: @diagnostics,
          required: @policy.required?, exit_code: exit_code, cached: false }
      end

      def exit_code
        statuses = @policy.required? ? @diagnostics.map { |scope| scope[:status] } : []
        return 2 if @tests[:status] == "unmeasured" || statuses.include?("unmeasured")
        return 1 if statuses.include?("findings") || @tests[:status] != "passed"

        0
      end
    end

    # Text is compact for repair prompts. JSON retains each location and disposition.
    class Report
      def initialize(data)
        @data = data
      end

      def to_s
        return "jez verify: #{@data[:error]}" if @data[:error]

        details = @data[:diagnostics].flat_map { |scope| lines(**scope) }
        [headline, @data.dig(:tests, :detail), *details].compact.join("\n")
      end

      private

      def headline
        status = %w[passed failed blocked].fetch(@data[:exit_code])
        cached = @data[:cached] ? " (cached)" : ""
        "jez verify: #{status}#{cached}, tests #{@data.dig(:tests, :status)}"
      end

      def lines(gate:, error: nil, findings: [], **)
        return ["#{gate} unmeasured: #{error}"] if error

        findings.map { |entry| line(gate, entry) }
      end

      def line(gate, entry)
        state = entry[:exception] ? "accepted" : gate
        detail = entry.fetch(:details).first
        ["#{state} #{entry[:path]}: #{entry[:message]}", detail].compact.join(" — ")
      end
    end
  end
end
