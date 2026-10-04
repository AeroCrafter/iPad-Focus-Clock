import SwiftUI
import FocusClockCore

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct QuoteStudioView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var searchText = ""
    @State private var copied = false
    @State private var validationMessage: String?
    @State private var remoteResults: [QuoteCandidate] = []
    @State private var remoteSearchTask: Task<Void, Never>?
    @State private var selectedCandidate: QuoteCandidate?
    private let quoteSearchClient = QuoteSearchClient()

    private var approvedCandidate: QuoteCandidate? {
        let normalized = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if let selectedCandidate, selectedCandidate.text == normalized {
            return QuoteLibrary.approvedCandidate(
                matching: normalized,
                among: [selectedCandidate],
                language: model.settings.language
            )
        }
        if let savedCandidate = model.savedQuoteCandidate, savedCandidate.text == normalized {
            return QuoteLibrary.approvedCandidate(
                matching: normalized,
                among: [savedCandidate],
                language: model.settings.language
            )
        }
        return QuoteLibrary.approvedCandidate(
            matching: draft,
            among: QuoteLibrary.candidates,
            language: model.settings.language
        )
    }

    private var isVerifiedQuote: Bool {
        approvedCandidate != nil
    }

    private var approvedSource: String? {
        approvedCandidate?.source
    }

    private var searchResults: [QuoteCandidate] {
        var seen = Set<String>()
        return (QuoteLibrary.search(searchText, language: model.settings.language) + remoteResults)
            .filter { seen.insert($0.text).inserted }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 18) {
                        Label(model.text.aiCurated, systemImage: "sparkles")
                            .font(.headline)
                            .foregroundStyle(FocusClockTheme.accent)

                        TextEditor(text: $draft)
                            .font(.system(size: 28, weight: .medium, design: .rounded))
                            .foregroundStyle(.white)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 150)
                            .onChange(of: draft) { _, value in
                                guard let selectedCandidate,
                                      selectedCandidate.text != value.trimmingCharacters(in: .whitespacesAndNewlines) else {
                                    return
                                }
                                self.selectedCandidate = nil
                            }

                        Divider().overlay(Color.white.opacity(0.12))

                        Label(
                            isVerifiedQuote ? model.text.attributionChecked : model.text.userEdited,
                            systemImage: isVerifiedQuote ? "checkmark.seal.fill" : "pencil"
                        )
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(isVerifiedQuote ? FocusClockTheme.mint : FocusClockTheme.accent)
                        Text(isVerifiedQuote ? model.text.verifiedQuoteDetail : model.text.userQuoteDetail)
                            .font(.caption)
                            .foregroundStyle(FocusClockTheme.secondaryText)

                        if let approvedSource {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(model.text.quoteSource.uppercased())
                                    .font(.caption2.weight(.semibold))
                                    .tracking(1.4)
                                    .foregroundStyle(FocusClockTheme.faintText)
                                Text(approvedSource)
                                    .font(.caption)
                                    .foregroundStyle(FocusClockTheme.secondaryText)
                                    .accessibilityIdentifier("quote-source")
                            }
                        }

                        HStack(spacing: 8) {
                            QuoteChip(title: model.settings.language == .chinese ? "专注" : "Focus")
                            QuoteChip(title: model.settings.language == .chinese ? "简短" : "Short")
                            QuoteChip(title: model.settings.language.title)
                        }
                    }
                    .padding(24)
                    .focusGlassCard(radius: 28)

                    HStack(spacing: 12) {
                        Button {
                            copyQuote()
                        } label: {
                            Label(copied ? model.text.copied : model.text.copyQuote, systemImage: copied ? "checkmark" : "doc.on.doc")
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .focusGlassButton()

                        Button {
                            guard QuoteLibrary.acceptsCustom(draft) else {
                                validationMessage = model.text.quoteValidationError
                                return
                            }
                            validationMessage = nil
                            model.replaceQuote(draft, candidate: approvedCandidate)
                            dismiss()
                        } label: {
                            Label(model.text.saveEdit, systemImage: "checkmark")
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .focusGlassButton(prominent: true)
                        .tint(FocusClockTheme.accent)
                    }

                    if let validationMessage {
                        Text(validationMessage)
                            .font(.caption)
                            .foregroundStyle(FocusClockTheme.coral)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text(model.text.curatedQuotes)
                            .font(.headline)

                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(FocusClockTheme.secondaryText)
                            TextField(model.text.searchQuotes, text: $searchText)
                                .textFieldStyle(.plain)
                                .submitLabel(.search)
                                .accessibilityIdentifier("quote-search")
                                .onChange(of: searchText) { _, query in
                                    remoteSearchTask?.cancel()
                                    remoteResults = []
                                    let normalizedQuery = QuoteSearchPolicy.normalized(query)
                                    guard QuoteSearchPolicy.shouldSearch(normalizedQuery) else { return }
                                    remoteSearchTask = Task {
                                        try? await Task.sleep(nanoseconds: 250_000_000)
                                        guard Task.isCancelled == false else { return }
                                        let results = await quoteSearchClient.search(
                                            query: normalizedQuery,
                                            language: model.settings.language
                                        )
                                        guard Task.isCancelled == false else { return }
                                        await MainActor.run { remoteResults = results }
                                    }
                                }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .focusGlassCard(radius: 16)

                        if searchText.isEmpty == false {
                            if searchResults.isEmpty {
                                Text(model.text.noQuoteResults)
                                    .font(.subheadline)
                                    .foregroundStyle(FocusClockTheme.secondaryText)
                            } else {
                                ForEach(searchResults) { candidate in
                                    Button {
                                        selectedCandidate = candidate
                                        draft = candidate.text
                                        validationMessage = nil
                                    } label: {
                                        HStack(spacing: 12) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(candidate.text)
                                                    .font(.subheadline.weight(.medium))
                                                    .multilineTextAlignment(.leading)
                                                if let source = candidate.source {
                                                    Text(source)
                                                        .font(.caption)
                                                        .foregroundStyle(FocusClockTheme.faintText)
                                                }
                                            }
                                            Spacer()
                                            Image(systemName: "arrow.up.left")
                                                .foregroundStyle(FocusClockTheme.accent)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 14)
                                        .frame(minHeight: 52)
                                    }
                                    .focusGlassButton()
                                    .accessibilityLabel(candidate.text)
                                }
                            }

                            Button {
                                Task {
                                    if let generated = await model.generateAIQuoteDraft(query: searchText) {
                                        selectedCandidate = nil
                                        draft = generated
                                        validationMessage = model.text.aiDraftReview
                                    } else {
                                        validationMessage = model.text.aiUnavailable
                                    }
                                }
                            } label: {
                                Label(
                                    model.quoteDraftIsGenerating ? model.text.generatingAIDraft : model.text.generateAIThemeDraft,
                                    systemImage: "sparkles"
                                )
                                .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .focusGlassButton()
                            .accessibilityIdentifier("ai-quote-search")
                        }
                    }
                    .padding(22)
                    .focusGlassCard(radius: 24)

                    Button {
                        model.refreshQuote()
                        draft = model.quoteText
                        selectedCandidate = QuoteLibrary.approvedCandidate(
                            matching: draft,
                            among: QuoteLibrary.candidates,
                            language: model.settings.language
                        )
                    } label: {
                        Label(model.text.refreshSuggestions, systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .focusGlassButton()

                    Button {
                        Task {
                            if let generated = await model.generateAIQuoteDraft() {
                                selectedCandidate = nil
                                draft = generated
                                validationMessage = model.text.aiDraftReview
                            } else {
                                validationMessage = model.text.aiUnavailable
                            }
                        }
                    } label: {
                            Label(
                            model.quoteDraftIsGenerating ? model.text.generatingAIDraft : model.text.generateAIDraft,
                            systemImage: "sparkles"
                        )
                        .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .focusGlassButton()

                    VStack(alignment: .leading, spacing: 12) {
                        Text(model.text.curationRules)
                            .font(.headline)
                        CurationRow(title: model.text.preferVerified)
                        CurationRow(title: model.text.excludeHarmful)
                        CurationRow(title: model.text.keepConcise)
                    }
                    .padding(22)
                    .focusGlassCard(radius: 24)
                }
                .padding(28)
            }
            .background(FocusClockTheme.pageGradient)
            .navigationTitle(model.text.quoteStudio)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.text.done) { dismiss() }
                        .focusGlassButton()
                }
            }
        }
        .onAppear {
            draft = model.quoteText
            selectedCandidate = model.savedQuoteCandidate ?? QuoteLibrary.approvedCandidate(
                matching: draft,
                among: QuoteLibrary.candidates,
                language: model.settings.language
            )
        }
        .onDisappear { remoteSearchTask?.cancel() }
    }

    private func copyQuote() {
#if os(iOS)
        UIPasteboard.general.string = draft
#elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(draft, forType: .string)
#endif
        copied = true
    }
}

private struct QuoteChip: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .focusGlass(in: Capsule())
    }
}

private struct CurationRow: View {
    let title: String

    var body: some View {
        Label(title, systemImage: "checkmark.circle.fill")
            .foregroundStyle(FocusClockTheme.mint)
            .font(.subheadline)
    }
}
