# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.8.0] - 2026-11-11

### Changed
- AI: migrated to NovaAIKit 1.0.0 (one AI feature set across Jordan's macOS apps). AI on/off switch, backend
  picker (Auto, Ollama, MLX, TinyLLM, TinyChat, OpenWebUI, Nova Gateway, OpenRouter, OpenAI), model picker,
  editable URLs, Auto failover with timeouts and retries, status indicator, and output validation. Settings > AI
  now hosts `NovaAISettingsView`; the "Describe it in English" section shows `NovaAIStatusIndicator` and where
  each suggestion came from ("AI · Ollama (model)" / "Built-in").
- "Describe it in English" always works: when AI is off, unreachable, or its reply fails the rsync allow-list
  validator (after one corrective retry), the new built-in phrase matcher (`RsyncIntentHeuristics`) proposes
  the command. Suggestions are still never executed automatically.

### Security
- API keys live only in the Keychain under `com.jkoch.rsyncgui.<backend>`, and are only sent over https.
  One-time migration moves the old OpenAI key (`com.digitalnoise.RsyncGUI` / `AIBackend_OpenAI_Key`) and the
  old OpenRouter key (`com.jordankoch.rsyncgui.openrouter`) and deletes the legacy items. Plaintext UserDefaults
  secrets of the removed backends are deleted.

### Removed
- The app's own AI client code: `AIBackendManager` (+Enhanced), `AIBackendStatusMenu`, `LLMLoadBalancerService`,
  `ModelRegistry`/`LoadBalancer`, `OpenRouterProvider`, `KeychainStore`, `LLMBackendType`, `LLMSupportTypes`.
- Google Cloud, Azure, AWS and IBM Watson backends (their stored secrets are deleted on first launch).

### Fixed
- Zero-warning Release build: app icon set entries with no valid macOS slot, and accent/widget background colour
  names that pointed at missing assets. The widget now takes its version from the project.

### Added (developed after 1.7.4; the load balancer below is superseded by NovaAIKit in this release)
- **Multi-model LLM load balancing.** Shared load balancer that spreads AI work
  across every enabled, healthy model using a least-busy policy with health-gated
  failover. Three independent, persisted toggles compose the pool: all local
  (Ollama + MLX), all frontier (OpenRouter, key in the macOS Keychain), and the
  optional Nova Gateway. Nova is never required — the feature works with zero Nova.
  New settings pane under Settings → AI Assist.
- **Describe-it-in-English rsync.** New field in the Job Editor's Basic tab: describe
  a sync in plain English and the balanced LLM proposes a concrete rsync command.
  The command is shown for review and pre-fills the builder on explicit action — it
  is never auto-executed.
- **`parseRsyncSuggestion` output validator.** Pure, network-free sanitizer that
  extracts only a valid rsync invocation and rejects shell chaining, command
  substitution, redirection, non-rsync programs, and program-executing rsync flags
  (`-e` / `--rsh` / `--rsync-path`) via a strict allow-list. Hardened with unit tests
  covering injection rejection, clean parse, and the graceful no-backend path.

### Changed
- App sandbox confirmed disabled for the app target (Hardened Runtime / notarization
  retained); required for local backend discovery and process-based MLX inference.

### Planned
- Performance improvements
- Additional features based on community feedback

## [1.0.0] - 2025-01-01

### Added
- Initial release
- Core functionality
- macOS native interface
- MIT License

---

*For detailed release notes, see [GitHub Releases](https://github.com/kochj23/RsyncGUI/releases).*
