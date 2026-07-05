enum AgentCommandClassifier {
    static func agentEvidence(in command: String) -> [String] {
        let normalized = command.lowercased()
        return [
            ".claude",
            "/tmp/claude-",
            "/private/tmp/claude-",
            "claude.app",
            "/claude",
            " claude ",
            "@openai/codex",
            ".codex",
            "/codex",
            " codex",
            ".omx",
            ".omx-runs",
            "oh-my-codex"
        ].filter { normalized.contains($0) }
    }
}
