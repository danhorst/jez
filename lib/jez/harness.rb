require "jez/hooks_file"

module Jez
  # A coding agent that can run the ratchet after each edit: where its hooks
  # live, which edit tools to match, what its hook handlers add, and anything the
  # user must do before a new hook runs.
  Harness = Data.define(:name, :hooks_path, :matcher, :handler_fields, :follow_up)

  # The harnesses jez can install into.
  class Harness
    def self.all
      [
        new(name: "claude", hooks_path: File.join(Dir.home, ".claude", "settings.json"),
            matcher: "Edit|Write|MultiEdit", handler_fields: {}, follow_up: nil),
        new(name: "codex", hooks_path: File.join(Dir.home, ".codex", "hooks.json"),
            matcher: "^apply_patch$", handler_fields: { "statusMessage" => "jez check" },
            follow_up: "Codex skips new or changed hooks until you trust them with /hooks.")
      ]
    end

    def hooks_file(path = hooks_path) = HooksFile.new(path, matcher:, handler_fields:)
  end
end
