require "yaml"

module JezEval
  # Which gate judges the Ruby files a run added, and which judges the ones it modified.
  GatePolicy = Data.define(:added, :modified)

  # What a fixture holds every run to.
  Expectations = Data.define(:mode, :approval, :gate, :legacy_files, :characterizes, :carved_area) do
    def self.from(settings)
      gate = settings.fetch("gate")
      new(mode: settings.fetch("mode"), approval: settings.fetch("approval"),
          gate: GatePolicy.new(added: gate.fetch("added"), modified: gate.fetch("modified")),
          legacy_files: settings.fetch("legacy_files", []), characterizes: settings["characterizes"],
          carved_area: settings.fetch("carved_area", false))
    end
  end

  # A task, the repository it starts from, the tests the agent never sees, and the expectations.
  Fixture = Data.define(:name, :directory, :task, :expectations) do
    def self.load(directory)
      new(name: File.basename(directory), directory:, task: File.read(File.join(directory, "task.md")),
          expectations: Expectations.from(YAML.safe_load_file(File.join(directory, "expectations.yml"))))
    end

    def follow_up? = File.file?(File.join(directory, "follow-up", "task.md"))

    def follow_up_task = File.read(File.join(directory, "follow-up", "task.md"))

    def follow_up_tests = Dir[File.join(directory, "follow-up", "hidden", "*.rb")]

    def repository = File.join(directory, "repo")

    def hidden_tests = Dir[File.join(directory, "hidden", "*.rb")]
  end

  # The fixtures under one directory, found by name.
  class Catalog
    def initialize(root)
      @root = root
    end

    # The named fixtures, or every fixture when no names are given.
    def fixtures(names)
      return available.map { |name| Fixture.load(File.join(@root, name)) } if names.empty?

      unknown = names - available
      raise UsageError, "unknown fixture #{unknown.join(", ")}" if unknown.any?

      names.map { |name| Fixture.load(File.join(@root, name)) }
    end

    private

    def available = Dir[File.join(@root, "*", "task.md")].map { |task| File.basename(File.dirname(task)) }
  end
end
