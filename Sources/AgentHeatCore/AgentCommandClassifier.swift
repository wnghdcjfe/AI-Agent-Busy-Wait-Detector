enum AgentCommandClassifier {
    static func agentEvidence(in command: String) -> [String] {
        let normalized = command.lowercased()
        var evidence = [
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

        let executable = normalized.split(separator: " ").first
            .flatMap { $0.split(separator: "/").last }
            .map(String.init)
        if executable == "claude", evidence.isEmpty {
            evidence.append("claude")
        }
        if executable == "codex", evidence.isEmpty {
            evidence.append("codex")
        }

        return evidence
    }
}
