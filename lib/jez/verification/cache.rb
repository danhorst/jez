require "tempfile"

module Jez
  module Verification
    # A single local success receipt. Enable only for deterministic, pinned projects.
    class Cache
      def initialize(snapshot, context)
        @path = snapshot.cache_path
        @key = fingerprint(snapshot.identity, context)
      end

      def fetch
        hit = read
        return hit.merge(cached: true) if hit

        result = yield
        write(result) if clean?(result)
        result
      end

      private

      def fingerprint(identity, context)
        inputs = [identity, context, RUBY_DESCRIPTION, RbConfig.ruby,
                  ENV.to_h.sort, source_digest, executables]
        Digest::SHA256.hexdigest(Marshal.dump(inputs))
      end

      def executables
        %w[mise ruby rake bundle].map do |tool|
          directories = ENV.fetch("PATH").split(File::PATH_SEPARATOR)
          path = directories.map { |dir| File.join(dir, tool) }.find { |file| File.executable?(file) }
          [path, path && File.stat(path).mtime]
        end
      end

      def source_digest
        files = Dir.glob("{lib/**/*.rb,exe/jez,Gemfile*,mise.toml}", base: ROOT).sort
        files.map { |file| [file, Digest::SHA256.file(File.join(ROOT, file)).hexdigest] }
      end

      def clean?(result)
        return false unless result[:exit_code].zero? && result.dig(:tests, :status) == "passed"

        result.fetch(:diagnostics).all? { |scope| scope[:status] == "passed" }
      end

      def read
        receipt = JSON.parse(File.read(@path), symbolize_names: true)
        receipt[:result] if receipt[:key] == @key && clean?(receipt.fetch(:result))
      rescue SystemCallError, JSON::ParserError, KeyError, TypeError, NoMethodError
        nil
      end

      def write(result)
        directory = File.dirname(@path)
        FileUtils.mkdir_p(directory)
        Tempfile.create("verify", directory) do |file|
          file.write(JSON.generate(key: @key, result:))
          file.close
          File.rename(file.path, @path)
        end
      rescue SystemCallError
        nil
      end
    end
  end
end
