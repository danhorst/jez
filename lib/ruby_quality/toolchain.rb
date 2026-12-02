module RubyQuality
  # RuboCop shares the project's bundle and Ruby so its plugins can load.
  # Other analyzers, and projects without a bundle, use jez's pinned gems.
  class Toolchain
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
      if (project = tool == "rubocop" && project_gemfile)
        [["mise", "-C", @directory, "exec", "--", "bundle", "exec", tool], environment(project).merge(PROJECT_RUBY)]
      else
        [["bundle", "exec", tool], environment(@gemfile)]
      end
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
