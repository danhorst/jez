require "json"
require "pathname"

module RubyQuality
  module Measures
    # Reek smells counted per method or class context. Reek reads .reek.yml only
    # from its working directory, so each file is checked from the directory of
    # its nearest config, which lets a carved area carry its own.
    class Reek
      CONFIG = ".reek.yml".freeze

      def initialize(toolchain:)
        @toolchain = toolchain
        @root = Pathname(toolchain.directory)
      end

      def baselined? = false

      def observe(sources)
        sources.flat_map { |source| observations_for(source.path, smells(source)) }
      end

      private

      def smells(source)
        path = Pathname(source.path)
        home = config_home(path)
        report = @toolchain.run("reek", "--format", "json", "--stdin-filename", path.relative_path_from(home).to_s,
                                stdin: source.content, accept: [0, 2], directory: (@root + home).to_s)
        JSON.parse(report)
      end

      def config_home(path)
        path.dirname.ascend.find { |directory| (@root + directory + CONFIG).file? } || Pathname(".")
      end

      def observations_for(path, smells)
        smells.group_by { |smell| smell.values_at("context", "smell_type") }.map do |(context, type), group|
          Observation.new(path:, context:, measure: "reek #{type}", value: group.size,
                          details: group.map { |smell| describe(smell) })
        end
      end

      def describe(smell)
        "line #{smell.fetch("lines").join(", ")}: #{smell.fetch("message")}"
      end
    end
  end
end
