import SwiftUI
import FocusClockCore

@preconcurrency import PhotosUI
import UIKit
@preconcurrency import Photos

struct BackgroundPickerView: View {
    @EnvironmentObject private var model: FocusClockAppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showLivePhotoPicker = false
    @State private var showLivePhotoAccessAlert = false

    var body: some View {
        let chooseFromPhotos = model.text.chooseFromPhotos
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(model.text.backgroundSubtitle)
                        .font(.title3)
                        .foregroundStyle(FocusClockTheme.secondaryText)

                    HStack(spacing: 10) {
                        ForEach(FocusBackground.allCases) { background in
                            Button {
                                model.selectBackground(background)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    BackgroundThumbnail(background: background)
                                    Text(model.text.backgroundTitle(background))
                                        .font(.caption.weight(.medium))
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .focusGlassButton()
                            .tint(model.hasCustomBackground == false && model.settings.background == background
                                  ? FocusClockTheme.accent
                                  : .clear)
                        }
                    }

                    if model.hasCustomBackground {
                        HStack {
                            Text(model.customBackgroundData == nil
                                 ? model.text.customLivePhotoSelected
                                 : model.text.customPhotoSelected)
                            Spacer()
                            Button(model.text.remove) { model.clearCustomBackground() }
                                .focusGlassButton()
                                .foregroundStyle(FocusClockTheme.coral)
                        }
                        .font(.subheadline)
                        .padding(18)
                        .focusGlassCard(radius: 18)
                        .background {
                            if let data = model.customBackgroundData {
                                CustomPreview(data: data)
                                    .clipShape(RoundedRectangle(cornerRadius: 18))
                            }
                        }
                    }

                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label(chooseFromPhotos, systemImage: "photo.on.rectangle.angled")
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

                    Button {
                        requestPersistentLivePhotoAccess()
                    } label: {
                        Label(model.text.chooseLivePhoto, systemImage: "livephoto")
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .focusGlassButton()
                    .accessibilityIdentifier("choose-live-photo")
                    .sheet(isPresented: $showLivePhotoPicker) {
                        LivePhotoPicker(
                            onPick: { livePhoto, assetIdentifier in
                                if !model.saveCustomLivePhoto(
                                    livePhoto,
                                    assetIdentifier: assetIdentifier
                                ) {
                                    showLivePhotoAccessAlert = true
                                }
                                showLivePhotoPicker = false
                            },
                            onFailure: {
                                showLivePhotoPicker = false
                                showLivePhotoAccessAlert = true
                            }
                        )
                    }

                    HStack {
                        Label(model.text.motionOn, systemImage: "livephoto")
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { model.settings.motionEnabled },
                            set: { value in model.updateSettings { $0.motionEnabled = value } }
                        ))
                            .labelsHidden()
                            .tint(FocusClockTheme.accent)
                    }
                    .padding(18)
                    .focusGlassCard(radius: 20)
                }
                .padding(28)
            }
            .background(FocusClockTheme.pageGradient)
            .navigationTitle(model.settings.language == .chinese ? "背景" : "Background")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    FocusDismissButton(title: model.text.done) { dismiss() }
                }
            }
        }
        .alert(model.text.livePhotoAccessTitle, isPresented: $showLivePhotoAccessAlert) {
            Button(model.text.openSettings) {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
            Button(model.text.cancel, role: .cancel) {}
        } message: {
            Text(model.text.livePhotoAccessDetail)
        }
    }

    private func requestPersistentLivePhotoAccess() {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized, .limited:
            showLivePhotoPicker = true
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                Task { @MainActor in
                    if status == .authorized || status == .limited {
                        showLivePhotoPicker = true
                    } else {
                        showLivePhotoAccessAlert = true
                    }
                }
            }
        case .denied, .restricted:
            showLivePhotoAccessAlert = true
        @unknown default:
            showLivePhotoAccessAlert = true
        }
    }
}

private struct LivePhotoPicker: UIViewControllerRepresentable {
    let onPick: (PHLivePhoto, String) -> Void
    let onFailure: () -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick, onFailure: onFailure, dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .livePhotos
        configuration.selectionLimit = 1
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let callback: LivePhotoCallback

        init(
            onPick: @escaping (PHLivePhoto, String) -> Void,
            onFailure: @escaping () -> Void,
            dismiss: DismissAction
        ) {
            callback = LivePhotoCallback(
                onPick: onPick,
                onFailure: onFailure,
                dismiss: dismiss
            )
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            let callback = self.callback
            guard let provider = results.first?.itemProvider else {
                Task { @MainActor in callback.dismiss() }
                return
            }
            guard let assetIdentifier = results.first?.assetIdentifier else {
                Task { @MainActor in
                    callback.onFailure()
                    callback.dismiss()
                }
                return
            }
            provider.loadObject(ofClass: PHLivePhoto.self) { object, _ in
                guard let livePhoto = object as? PHLivePhoto else {
                    Task { @MainActor in
                        callback.onFailure()
                        callback.dismiss()
                    }
                    return
                }
                let box = LivePhotoBox(livePhoto)
                Task { @MainActor in
                    callback.onPick(box.value, assetIdentifier)
                    callback.dismiss()
                }
            }
        }
    }
}

private final class LivePhotoCallback: @unchecked Sendable {
    let onPick: (PHLivePhoto, String) -> Void
    let onFailure: () -> Void
    let dismiss: DismissAction

    init(
        onPick: @escaping (PHLivePhoto, String) -> Void,
        onFailure: @escaping () -> Void,
        dismiss: DismissAction
    ) {
        self.onPick = onPick
        self.onFailure = onFailure
        self.dismiss = dismiss
    }
}

private final class LivePhotoBox: @unchecked Sendable {
    let value: PHLivePhoto

    init(_ value: PHLivePhoto) {
        self.value = value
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
        if let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill().opacity(0.16)
        }
    }
}
