require "open3"

module RubyQuality
  # Runs external commands; the only place the program touches the operating system.
  class Shell
    # What a finished command printed and how it exited.
    Result = Data.define(:stdout, :stderr, :exit_code) do
      def success? = exit_code.zero?

      # The command's output when it succeeded; otherwise whatever the block makes of the failure.
      def output = success? ? stdout : yield(self)
    end

    def run(*argv, chdir:, stdin: "", env: {})
      stdout, stderr, status = Open3.capture3(env, *argv, stdin_data: stdin, chdir:)
      Result.new(stdout:, stderr:, exit_code: status.exitstatus)
    rescue SystemCallError => error
      raise ToolError, "#{argv.first}: #{error.message}"
    end
  end
end
