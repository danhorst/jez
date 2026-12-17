require "rbconfig"

module RubyQuality
  # RuboCop shares the project's bundle and Ruby so its plugins can load.
  # Other analyzers, and projects without a bundle, use jez's pinned gems.
  class Toolchain
    RUBOCOP_BATCH = File.expand_path("rubocop_batch.rb", __dir__)
    GEMFILE = File.expand_path("../../Gemfile", __dir__)
    INHERITED_BUNDLER = %w[RUBYOPT RUBYLIB BUNDLER_SETUP BUNDLER_VERSION].freeze
    PROJECT_RUBY = { "GEM_HOME" => nil, "GEM_PATH" => nil }.freeze

    attr_reader :directory

    def initialize(directory:, shell: Shell.new, gemfile: GEMFILE)
      @directory = directory
      @shell = shell
      @gemfile = gemfile
    end

    def run(tool, *, stdin: "", accept: [0], directory: @directory)
      command, env = invocation(tool)
      result = @shell.run(*command, *, stdin:, env:, chdir: directory)
      return result.stdout if accept.include?(result.exit_code)

      raise ToolError, "#{tool} exited #{result.exit_code}: #{result.stderr.lines.first(5).join.strip}"
    end

    private

    def invocation(tool)
      executable = tool == "rubocop_batch" ? ["ruby", RUBOCOP_BATCH] : [tool]
      if (project = %w[rubocop rubocop_batch].include?(tool) && project_gemfile)
        command = ["mise", "-C", @directory, "exec", "--", "bundle", "exec", *executable]
        [command, environment(project).merge(PROJECT_RUBY)]
      else
        [["bundle", "exec", *executable], pinned_environment]
      end
    end

    # A login shell can put the system Bundler ahead of the Ruby selected by mise.
    def pinned_environment
      path = [File.dirname(RbConfig.ruby), ENV.fetch("PATH", nil)].compact.join(File::PATH_SEPARATOR)
      environment(@gemfile).merge("PATH" => path)
    end

    def project_gemfile
      %w[gems.rb Gemfile].map { |name| File.join(@directory, name) }.find { |path| File.file?(path) }
    end

    def environment(gemfile)
      names = INHERITED_BUNDLER + ENV.keys.grep(/\ABUNDLE_/)
      names.to_h { |name| [name, nil] }.merge("BUNDLE_GEMFILE" => gemfile)
    end
  end
end
