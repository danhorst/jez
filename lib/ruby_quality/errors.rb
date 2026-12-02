module RubyQuality
  # Base for failures reported as a usage or tool error rather than a gate result.
  class Error < StandardError; end

  # An argument or environment problem the caller must correct.
  class UsageError < Error
    def self.with_banner(error, banner) = new("#{error.message}\n#{banner}")
  end

  # An external tool or git failed in a way no gate can judge.
  class ToolError < Error; end
end
