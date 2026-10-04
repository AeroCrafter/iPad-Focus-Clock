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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 18) {
                        Label("AI curated", systemImage: "sparkles")
                            .font(.headline)
                            .foregroundStyle(FocusClockTheme.accent)

                        TextEditor(text: $draft)
                            .font(.system(size: 28, weight: .medium, design: .rounded))
                            .foregroundStyle(.white)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 150)

                        Divider().overlay(Color.white.opacity(0.12))

                        Label("Attribution checked", systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(FocusClockTheme.mint)
                        Text("This quote has been filtered before use.")
                            .font(.caption)
                            .foregroundStyle(FocusClockTheme.secondaryText)

                        HStack(spacing: 8) {
                            QuoteChip(title: "Focus")
                            QuoteChip(title: "Short")
                            QuoteChip(title: model.settings.language.title)
                        }
                    }
                    .padding(24)
                    .focusGlassCard(radius: 28)

                    HStack(spacing: 12) {
                        Button {
                            copyQuote()
                        } label: {
                            Label(copied ? "Copied" : "Copy quote", systemImage: copied ? "checkmark" : "doc.on.doc")
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .focusGlassButton()

                        Button {
                            model.replaceQuote(draft)
                            dismiss()
                        } label: {
                            Label("Save edit", systemImage: "checkmark")
                                .frame(maxWidth: .infinity, minHeight: 54)
                        }
                        .focusGlassButton(prominent: true)
                        .tint(FocusClockTheme.accent)
                    }

                    Button {
                        model.refreshQuote()
                        draft = model.quoteText
                    } label: {
                        Label("Refresh suggestions", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .focusGlassButton()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Curation rules")
                            .font(.headline)
                        CurationRow(title: "Prefer verified sources")
                        CurationRow(title: "Exclude harmful content")
                        CurationRow(title: "Keep it concise")
                    }
                    .padding(22)
                    .focusGlassCard(radius: 24)
                }
                .padding(28)
            }
            .background(FocusClockTheme.pageGradient)
            .navigationTitle("Quote studio")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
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
