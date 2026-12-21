require "digest"
require "json"

module Jez
  module Verification
    # Evaluate the same measures as jez check, preserving structured finding evidence.
    class Diagnostics
      def initialize(snapshot, policy, root)
        @snapshot = snapshot
        @policy = policy
        @root = root
      end

      def run(checkout)
        @policy.scopes(checkout).map do |name, paths|
          inspect_scope(name, paths)
        end
      end

      private

      def inspect_scope(name, paths)
        findings = measure(name, paths)
        status = findings.all? { |entry| entry[:exception] } ? "passed" : "findings"
        { gate: name, status:, paths:, findings: }
      rescue RubyQuality::Error, JSON::ParserError, KeyError, SystemCallError => error
        { gate: name, status: "unmeasured", paths:, error: error.message }
      end

      def measure(name, paths)
        validate_files(paths)
        base = @snapshot.base || ("0" * 40)
        result = checker(name).run(base:, paths:)
        result.findings.map { |finding| evidence(finding, name) }
      end

      def validate_files(paths)
        invalid = paths.find { |path| File.symlink?(File.join(@root, path)) }
        raise RubyQuality::ToolError, "cannot verify symbolic link #{invalid}" if invalid
      end

      def checker(name)
        options = RubyQuality::Options.parse({ "strict" => ["--strict"], "ratchet" => [] }.fetch(name))
        shell = @snapshot.shell
        repository = RubyQuality::Repository.new(root: @root, shell:)
        toolchain = RubyQuality::Toolchain.new(directory: @root, shell:)
        RubyQuality::Check.new(repository:, gate: options.gate, measures: options.measures(toolchain))
      end

      def evidence(finding, name)
        data = finding.observation.to_h
        message = finding.to_s
        hash = Digest::SHA256.file(File.join(@root, data[:path])).hexdigest
        id = Digest::SHA256.hexdigest(JSON.generate([name, hash, data, message]))
        data.merge(id:, message:, exception: @policy.exception(id))
      end
    end
  end
end
