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
    @State private var copied = false
    @State private var validationMessage: String?

    private var isVerifiedQuote: Bool {
        QuoteLibrary.filtered(QuoteLibrary.candidates, language: model.settings.language)
            .contains { $0.text == draft.trimmingCharacters(in: .whitespacesAndNewlines) }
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
                                validationMessage = "Use one line, keep it under 120 characters, and remove links."
                                return
                            }
                            validationMessage = nil
                            model.replaceQuote(draft)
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

                    Button {
                        model.refreshQuote()
                        draft = model.quoteText
                    } label: {
                        Label(model.text.refreshSuggestions, systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .focusGlassButton()

                    Button {
                        Task {
                            if let generated = await model.generateAIQuoteDraft() {
                                draft = generated
                                validationMessage = "AI draft — review it before saving."
                            } else {
                                validationMessage = "Apple Intelligence is not available right now."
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
                }
            }
        }
        .onAppear { draft = model.quoteText }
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
