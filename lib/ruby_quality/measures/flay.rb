require "fileutils"
require "tmpdir"

module RubyQuality
  module Measures
    # Flay duplication across the whole scope. Flay reads only files on disk and
    # silently skips missing ones, so the sources are written to a scratch tree first.
    class Flay
      ITEM = /^\d+\) (?<similarity>\w+) code found in (?<node>:\w+) \(mass(?:\*\d+)? = (?<mass>\d+)\)/
      LOCATION = /^\s+(\S+:\d+)/

      def initialize(toolchain:, mass:)
        @toolchain = toolchain
        @mass = mass
      end

      def baselined? = false

      def observe(sources)
        return [] if sources.empty?

        items(report(sources)).map { |header, locations| observation(header, locations) }
      end

      private

      def report(sources)
        Dir.mktmpdir("ruby-quality-flay") do |directory|
          sources.each { |source| write(directory, source) }
          @toolchain.run("flay", "--mass", @mass.to_s, *sources.map(&:path), directory:)
        end
      end

      def write(directory, source)
        path = File.join(directory, source.path)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, source.content)
      end

      def items(report)
        report.split(/^(?=\d+\) )/).filter_map do |chunk|
          ITEM.match(chunk)&.then { |header| [header, chunk.scan(LOCATION).flatten] }
        end
      end

      def observation(header, locations)
        Observation.new(path: locations.first.sub(/:\d+\z/, ""), context: locations.join(", "), measure: "flay",
                        value: header[:mass].to_i, details: ["#{header[:similarity].downcase} #{header[:node]}"])
      end
    end
  end
end
