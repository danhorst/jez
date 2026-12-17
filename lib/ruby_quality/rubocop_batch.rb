# Executed inside the target bundle. Keep each CLI's stdin path and bytes independent
# so even historical sources see the working tree's nested configs and plugins.
require "rubocop"
require "json"
require "stringio"

# Run one conventional stdin check per snapshot, sharing Ruby and gem startup.
class RubocopBatch
  def initialize(flags)
    @flags = flags
  end

  def run(entries)
    results = entries.map { |path, encoded| inspect_source(path, encoded) }
    $stdout.puts JSON.generate(results)
  end

  private

  def inspect_source(path, encoded)
    $stdin = StringIO.new(encoded.unpack1("m0"))
    $stdout = StringIO.new
    status = RuboCop::CLI.new.run([*@flags, path])
    exit 2 unless [0, 1].include?(status)

    JSON.parse($stdout.string)
  ensure
    $stdin = STDIN
    $stdout = STDOUT
  end
end

RubocopBatch.new(ARGV).run(JSON.parse($stdin.read))
