require "shellwords"
require "tempfile"
require_relative "../../ruby_quality/errors"
require_relative "../../ruby_quality/shell"

module Jez
  module Verification
    # Install only in this repository. Keep an existing hook executable and honor its exit code.
    class Hook
      MARKER = "# jez staged verification".freeze

      def initialize(options)
        @options = options
        @previous = nil
      end

      def install
        flags = @options.keys - %i[git-hook dry-run]
        raise OptionParser::InvalidArgument, "install --git-hook separately" if flags.any?

        puts apply
        0
      end

      private

      def apply
        path = hook_path
        return "Already installed at #{path}" if installed?(path)

        @previous = "#{path}.before-jez"
        validate(path)
        return "Would install staged verification at #{path}" if @options[:"dry-run"]

        write_hook(path)
        "Installed staged verification at #{path}"
      end

      def hook_path
        result = git("config", "--get", "core.hooksPath")
        unless result.exit_code == 1
          raise RubyQuality::UsageError, "custom core.hooksPath: chain jez verify --staged in your hook manager"
        end

        git("rev-parse", "--path-format=absolute", "--git-path", "hooks/pre-commit").output do |error|
          raise RubyQuality::UsageError, error.stderr.strip
        end.chomp
      end

      def git(*) = RubyQuality::Shell.new.run("git", *, chdir: Dir.pwd)

      def installed?(path)
        File.file?(path) && !File.symlink?(path) && File.readlines(path).include?("#{MARKER}\n")
      end

      def validate(path)
        return unless File.symlink?(path) || File.exist?(@previous) || File.symlink?(@previous)

        raise RubyQuality::UsageError, "refusing to replace an existing hook link or backup"
      end

      def write_hook(path)
        directory = File.dirname(path)
        FileUtils.mkdir_p(directory)
        Tempfile.create("pre-commit", directory) do |file|
          publish(file.path, path)
        end
      end

      def publish(temp, path)
        File.write(temp, script)
        File.chmod(0o755, temp)
        File.link(path, @previous) if File.exist?(path)
        File.rename(temp, path)
      end

      def script
        executable = Shellwords.escape(File.join(ROOT, "exe/jez"))
        <<~SH
          #!/bin/sh
          #{MARKER}
          if [ -x "$0.before-jez" ]; then "$0.before-jez" "$@" || exit $?; fi
          exec #{executable} verify --staged
        SH
      end
    end
  end
end
