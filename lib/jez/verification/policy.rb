require "yaml"

module Jez
  module Verification
    # Only the selected base can authorize a test command or accept an exact finding.
    class Policy
      DEFAULTS = { "added" => "strict", "modified" => "ratchet", "diagnostics" => "required",
                   "exceptions" => [], "tests" => %w[rake test], "cache" => false }.freeze

      def initialize(text, overrides:)
        settings = text ? YAML.safe_load(text) : {}
        validate_keys(settings)
        @values = DEFAULTS.merge(settings)
        validate
        @values.merge!(overrides)
      end

      def command = @values.fetch("tests")
      def required? = @values.fetch("diagnostics") == "required"
      def cache? = @values.fetch("cache")

      def exception(id)
        @values.fetch("exceptions").find { |entry| entry.fetch("id") == id }
      end

      def scopes(checkout)
        paths = checkout.changes
        paths.reject { |_, files| files.empty? }.group_by { |key, _| @values.fetch(key) }
             .transform_values { |entries| entries.flat_map(&:last) }
      end

      private

      def validate_keys(settings)
        return if settings.is_a?(Hash) && unknown(settings).empty?

        raise RubyQuality::UsageError, "invalid or unknown .jez.yml settings"
      end

      def unknown(settings) = settings.keys - DEFAULTS.keys

      def validate
        check("tests") { strings?(command) && !command.empty? }
        check("cache") { [true, false].include?(cache?) }
        validate_gates
        validate_exceptions
      end

      def validate_gates
        check("diagnostics") { %w[required advisory].include?(@values["diagnostics"]) }
        %w[added modified].each { |key| RubyQuality::Gate.named(@values[key]) }
      end

      def validate_exceptions
        exceptions = @values["exceptions"]
        check("exceptions") { exceptions.is_a?(Array) && exceptions.all? { |entry| valid_exception?(entry) } }
      end

      def strings?(items)
        items.is_a?(Array) && items.all? { |item| item.is_a?(String) && !item.strip.empty? }
      end

      def valid_exception?(entry)
        entry.is_a?(Hash) && strings?(exception_fields(entry))
      end

      def exception_fields(entry) = entry.values_at("id", "reason", "revisit")

      def check(key)
        raise RubyQuality::UsageError, "invalid .jez.yml #{key}" unless yield
      end
    end
  end
end
