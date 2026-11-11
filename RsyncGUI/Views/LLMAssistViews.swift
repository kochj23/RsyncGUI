//
//  LLMAssistViews.swift
//  RsyncGUI
//
//  UI for the "Describe it in English" rsync assistant (NovaAIKit) and the AI
//  settings pane. The assistant NEVER executes anything — it only surfaces a validated
//  command for review and pre-fills the builder on explicit user action.
//
//  Author: Jordan Koch
//

import SwiftUI
import NovaAIKit

// MARK: - Assistant view model

@MainActor
final class RsyncAssistViewModel: ObservableObject {
    @Published var intent: String = ""
    @Published var isGenerating = false
    /// The model's raw reply (only when the suggestion came from AI).
    @Published var rawResponse: String?
    @Published var parsed: RsyncCommand?
    /// "AI · Ollama (qwen3:8b)" or "Built-in".
    @Published var sourceLabel: String?
    @Published var isAISuggestion = false
    /// Why the built-in suggestion was used (AI off / unreachable / reply rejected), or nil.
    @Published var notice: String?
    /// True when AI answered but its reply failed the safety validator (twice) and was replaced.
    @Published var rejected = false

    let ai: NovaAI

    init(ai: NovaAI? = nil) {
        self.ai = ai ?? AppAI.shared
    }

    /// Always usable: with AI off or down the built-in phrase matcher answers.
    var isAvailable: Bool { true }

    /// Ask AI (Auto failover, retries, timeouts) for a command and validate it; on any failure use the built-in
    /// suggestion. Never throws, never executes anything.
    func generate(sources: [String], destination: String?) async {
        let trimmed = intent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        isGenerating = true
        rawResponse = nil
        parsed = nil
        notice = nil
        rejected = false
        defer { isGenerating = false }

        let request = NovaAIRequest(prompt: RsyncPromptBuilder.userPrompt(intent: trimmed, sources: sources,
                                                                          destination: destination),
                                    system: RsyncPromptBuilder.systemPrompt(), temperature: 0.2, maxTokens: 300)
        let result = await ai.generate(request, validate: RsyncSuggestionValidator.validate) {
            RsyncIntentHeuristics.suggest(intent: trimmed, sources: sources, destination: destination)
        }
        parsed = result.value
        sourceLabel = result.source.label
        isAISuggestion = result.isAI
        rawResponse = result.response?.text
        switch result.source {
        case .ai: notice = nil
        case .fallback(.disabled): notice = "AI is off — suggested by the built-in phrase matcher."
        case .fallback(.unavailable(let why)): notice = "AI unavailable (\(why)) — suggested by the built-in phrase matcher."
        case .fallback(.validationFailed):
            rejected = true
            notice = "The AI reply was not a clean rsync command and was rejected for safety — showing the built-in suggestion."
        }
    }
}

// MARK: - Embeddable assistant section (used in the Job editor)

struct RsyncAssistSection: View {
    @Binding var job: SyncJob
    @StateObject private var model = RsyncAssistViewModel()
    @State private var applied = false

    var body: some View {
        FormSection(title: "Describe it in English (AI)") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Describe what you want in plain English. AI (or the built-in matcher when AI is off) proposes an rsync command for you to review — nothing runs automatically.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    NovaAIStatusIndicator(ai: model.ai)
                }

                HStack(alignment: .top, spacing: 8) {
                    TextField("e.g. mirror Photos to the NAS, skip video files, delete extras on the destination",
                              text: $model.intent, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1...3)
                        .disabled(!model.isAvailable || model.isGenerating)

                    Button {
                        Task {
                            applied = false
                            await model.generate(sources: job.sources, destination: job.destination)
                        }
                    } label: {
                        if model.isGenerating {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("Suggest", systemImage: "sparkles")
                        }
                    }
                    .disabled(!model.isAvailable || model.isGenerating ||
                              model.intent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if let notice = model.notice {
                    Label(notice, systemImage: model.rejected ? "xmark.octagon" : "info.circle")
                        .font(.caption)
                        .foregroundColor(model.rejected ? .red : .secondary)
                }

                if let command = model.parsed {
                    reviewCard(command)
                }
            }
        }
    }

    @ViewBuilder
    private func reviewCard(_ command: RsyncCommand) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Suggested command (review before running):")
                    .font(.caption).bold()
                Spacer()
                if let label = model.sourceLabel {
                    Label(label, systemImage: model.isAISuggestion ? "sparkles" : "wand.and.rays")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Text(command.displayString)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))

            Label("This is only a suggestion. It will not run until you start the job yourself.",
                  systemImage: "hand.raised")
                .font(.caption2)
                .foregroundColor(.secondary)

            HStack {
                Button {
                    job.options = command.applied(to: job.options)
                    if job.sources.first?.isEmpty ?? true, let firstSource = command.sources.first,
                       firstSource != "SRC" {
                        job.sources = [firstSource]
                    }
                    if job.destination.isEmpty, let dest = command.destination, dest != "DEST" {
                        job.destination = dest
                    }
                    applied = true
                } label: {
                    Label("Apply flags to builder", systemImage: "arrow.down.doc")
                }

                if applied {
                    Label("Applied", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - AI settings pane

struct LLMSettingsView: View {
    var body: some View {
        NovaAISettingsView(ai: AppAI.shared,
                           footer: "When AI is off or unreachable, \"Describe it in English\" uses RsyncGUI's built-in phrase matcher. Suggestions are never run automatically.")
    }
}
