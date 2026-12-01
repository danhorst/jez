module RubyQuality
  # RuboCop shares the project's bundle and Ruby so its plugins can load.
  # Other analyzers, and projects without a bundle, use jez's pinned gems.
  class Toolchain
    GEMFILE = File.expand_path("../../Gemfile", __dir__)
    INHERITED_BUNDLER = %w[RUBYOPT RUBYLIB BUNDLER_SETUP BUNDLER_VERSION].freeze

    attr_reader :directory

    def initialize(directory:, shell: Shell.new, gemfile: GEMFILE)
      @directory = directory
      @shell = shell
      @gemfile = gemfile
    end

    def run(tool, *, stdin: "", accept: [0], directory: @directory)
      project = tool == "rubocop" && project_gemfile
      command = project ? ["mise", "-C", @directory, "exec", "--"] : []
      result = @shell.run(*command, "bundle", "exec", tool, *,
                          stdin:, env: environment(project), chdir: directory)
      return result.stdout if accept.include?(result.exit_code)

      raise ToolError, "#{tool} exited #{result.exit_code}: #{result.stderr.lines.first(5).join.strip}"
    end

    private

    def project_gemfile
      %w[gems.rb Gemfile].map { |name| File.join(@directory, name) }.find { |path| File.file?(path) }
    end

    def environment(project)
      names = INHERITED_BUNDLER + ENV.keys.grep(/\ABUNDLE_/)
      names += %w[GEM_HOME GEM_PATH] if project
      names.to_h { |name| [name, nil] }.merge("BUNDLE_GEMFILE" => project || @gemfile)
    end
  end
end
