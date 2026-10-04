import SwiftUI
import FocusClockCore

#if os(iOS)
import PhotosUI
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct BackgroundPickerView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.dismiss) private var dismiss
#if os(iOS)
    @State private var selectedPhoto: PhotosPickerItem?
#endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Choose a calm scene for your focus session.")
                        .font(.title3)
                        .foregroundStyle(FocusClockTheme.secondaryText)

                    HStack(spacing: 10) {
                        ForEach(FocusBackground.allCases) { background in
                            Button {
                                model.updateSettings { $0.background = background }
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    BackgroundThumbnail(background: background)
                                    Text(background.title)
                                        .font(.caption.weight(.medium))
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .focusGlassButton()
                            .tint(model.settings.background == background ? FocusClockTheme.accent : .clear)
                        }
                    }

                    if let data = model.customBackgroundData {
                        HStack {
                            Text("Custom photo selected")
                            Spacer()
                            Button("Remove") { model.clearCustomBackground() }
                                .foregroundStyle(FocusClockTheme.coral)
                        }
                        .font(.subheadline)
                        .padding(18)
                        .focusGlassCard(radius: 18)
                        .background(CustomPreview(data: data).clipShape(RoundedRectangle(cornerRadius: 18)))
                    }

#if os(iOS)
                    PhotosPicker(selection: $selectedPhoto, matching: .any(of: [.images, .livePhotos])) {
                        Label("Choose from Photos or Live Photos", systemImage: "photo.on.rectangle.angled")
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .focusGlassButton()
                    .onChange(of: selectedPhoto) { _, item in
                        guard let item else { return }
                        Task {
                            if let data = try? await item.loadTransferable(type: Data.self) {
                                await MainActor.run { model.saveCustomBackground(data) }
                            }
                        }
                    }
#else
                    Text("Photo selection is available on iPad.")
                        .foregroundStyle(FocusClockTheme.secondaryText)
#endif

                    HStack {
                        Label("Motion on", systemImage: "livephoto")
                        Spacer()
                        Toggle("", isOn: .constant(model.settings.background.isLive))
                            .labelsHidden()
                            .tint(FocusClockTheme.accent)
                    }
                    .padding(18)
                    .focusGlassCard(radius: 20)
                }
                .padding(28)
            }
            .background(FocusClockTheme.pageGradient)
            .navigationTitle("Background")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct BackgroundThumbnail: View {
    let background: FocusBackground

    var body: some View {
        FocusBackgroundView(background: background)
            .frame(height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if background.isLive {
                    Image(systemName: "livephoto")
                        .padding(8)
                        .foregroundStyle(.white)
                }
            }
    }
}

private struct CustomPreview: View {
    let data: Data

    var body: some View {
#if os(iOS)
        if let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill().opacity(0.16)
        }
#elseif os(macOS)
        if let image = NSImage(data: data) {
            Image(nsImage: image).resizable().scaledToFill().opacity(0.16)
        }
#endif
    }
}
