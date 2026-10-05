import SwiftUI
import FocusClockCore
import UIKit
@preconcurrency import Photos
@preconcurrency import PhotosUI

enum FocusClockTheme {
    static let background = Color.black
    static let surface = Color(red: 0.035, green: 0.036, blue: 0.043)
    static let surfaceRaised = Color(red: 0.065, green: 0.066, blue: 0.076)
    static let secondarySurface = Color(red: 0.10, green: 0.105, blue: 0.12)
    static let accent = Color(red: 0.70, green: 0.76, blue: 0.88)
    static let accentSoft = Color(red: 0.50, green: 0.56, blue: 0.68)
    static let warm = Color.white.opacity(0.82)
    static let mint = Color(red: 0.40, green: 0.90, blue: 0.72)
    static let coral = Color(red: 1.0, green: 0.40, blue: 0.36)
    static let secondaryText = Color.white.opacity(0.58)
    static let faintText = Color.white.opacity(0.34)
    static let hairline = Color.white.opacity(0.09)

    static let pageGradient = LinearGradient(
        colors: [
            Color(red: 0.025, green: 0.026, blue: 0.032),
            .black,
            Color(red: 0.012, green: 0.012, blue: 0.016)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

struct FocusPageBackground: View {
    var body: some View {
        ZStack {
            FocusClockTheme.pageGradient
            RadialGradient(
                colors: [Color.white.opacity(0.035), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}

struct MinimalFlipClock: View {
    let totalSeconds: Int
    var labels: [String] = ["HOUR", "MIN", "SEC"]
    var spacing: CGFloat = 18
    var onAdjust: ((Int, Int) -> Void)? = nil

    private var values: [String] {
        let seconds = max(0, totalSeconds)
        return [
            String(format: "%02d", seconds / 3600),
            String(format: "%02d", (seconds % 3600) / 60),
            String(format: "%02d", seconds % 60)
        ]
    }

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(values.indices, id: \.self) { index in
                FlipClockUnit(
                    value: values[index],
                    label: labels[index],
                    identifier: ["hour", "minute", "second"][index],
                    onAdjust: onAdjust.map { callback in
                        { delta in callback(index, delta) }
                    }
                )
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct FlipClockUnit: View {
    let value: String
    let label: String
    let identifier: String
    let onAdjust: ((Int) -> Void)?

    var body: some View {
        VStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.075, green: 0.075, blue: 0.088),
                                Color(red: 0.025, green: 0.025, blue: 0.031)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Text(value)
                    .font(.system(size: 190, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.36)
                    .foregroundStyle(Color.white.opacity(0.96))
                    .padding(.horizontal, 12)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.18), value: value)

                if onAdjust != nil {
                    VStack(spacing: 7) {
                        Image(systemName: "chevron.up")
                        Image(systemName: "chevron.down")
                    }
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.22))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 12)
                    .accessibilityHidden(true)
                }

                Rectangle()
                    .fill(Color.black.opacity(0.88))
                    .frame(height: 3)

                Rectangle()
                    .fill(Color.white.opacity(0.04))
                    .frame(height: 1)
                    .offset(y: -2)
            }
            .aspectRatio(0.84, contentMode: .fit)
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.72), radius: 20, y: 14)

            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(2.3)
                .foregroundStyle(FocusClockTheme.faintText)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .highPriorityGesture(
            DragGesture(minimumDistance: 18)
                .onEnded { gesture in
                    guard abs(gesture.translation.height) > abs(gesture.translation.width),
                          abs(gesture.translation.height) > 24 else { return }
                    adjust(by: gesture.translation.height < 0 ? 1 : -1)
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier("clock-unit-\(identifier)")
        .accessibilityValue(value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                adjust(by: 1)
            case .decrement:
                adjust(by: -1)
            @unknown default:
                break
            }
        }
    }

    private func adjust(by delta: Int) {
        guard let onAdjust else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        onAdjust(delta)
    }
}

struct OfficialGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let interactive: Bool
    let tint: Color?

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 27.0, *) {
            let glass = interactive ? Glass.regular.interactive() : Glass.regular
            if let tint {
                content
                    .background(Color.white.opacity(0.025), in: shape)
                    .glassEffect(glass.tint(tint), in: shape)
                    .overlay(shape.stroke(FocusClockTheme.hairline, lineWidth: 0.8))
            } else {
                content
                    .background(Color.white.opacity(0.025), in: shape)
                    .glassEffect(glass, in: shape)
                    .overlay(shape.stroke(FocusClockTheme.hairline, lineWidth: 0.8))
            }
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(FocusClockTheme.hairline, lineWidth: 0.8))
        }
    }
}

extension View {
    func focusGlass<S: Shape>(
        in shape: S,
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        modifier(OfficialGlassModifier(shape: shape, interactive: interactive, tint: tint))
    }

    func focusGlassCard(
        radius: CGFloat = 24,
        interactive: Bool = false,
        tint: Color? = nil
    ) -> some View {
        focusGlass(
            in: RoundedRectangle(cornerRadius: radius, style: .continuous),
            interactive: interactive,
            tint: tint
        )
    }

    @ViewBuilder
    func focusGlassButton(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, macOS 27.0, *) {
            if prominent {
                buttonStyle(.glassProminent)
            } else {
                buttonStyle(.glass)
            }
        } else {
            buttonStyle(.borderless)
        }
    }
}

struct FocusDismissButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 42, height: 42)
        }
        .buttonStyle(.plain)
        .focusGlass(in: Circle(), interactive: true)
        .accessibilityLabel(title)
        .accessibilityIdentifier(title)
    }
}

struct FocusBackgroundView: View {
    let background: FocusBackground
    var imageData: Data? = nil
    var motionEnabled = true
    var livePhoto: PHLivePhoto? = nil
    var dimmed = false

    var body: some View {
        ZStack {
            if let livePhoto {
                LivePhotoSurface(livePhoto: livePhoto, motionEnabled: motionEnabled)
            } else if let imageData {
                CustomBackgroundImage(data: imageData, motionEnabled: motionEnabled)
            } else {
                switch background {
                case .coast:
                    LinearGradient(
                        colors: [
                            Color(red: 0.10, green: 0.16, blue: 0.25),
                            Color(red: 0.16, green: 0.12, blue: 0.19),
                            .black
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    CoastSilhouette()
                case .forest:
                    LinearGradient(
                        colors: [Color(red: 0.07, green: 0.15, blue: 0.15), .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    ForestSilhouette()
                case .sunrise:
                    LinearGradient(
                        colors: [Color(red: 0.26, green: 0.16, blue: 0.14), Color(red: 0.08, green: 0.09, blue: 0.14), .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                case .charcoal:
                    RadialGradient(
                        colors: [Color(red: 0.16, green: 0.18, blue: 0.22), .black],
                        center: .topTrailing,
                        startRadius: 40,
                        endRadius: 800
                    )
                }
            }
        }
        .overlay(Color.black.opacity(dimmed ? 0.52 : 0.12))
        .ignoresSafeArea()
    }
}

private struct LivePhotoSurface: UIViewRepresentable {
    let livePhoto: PHLivePhoto
    let motionEnabled: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.livePhoto = livePhoto
        view.contentMode = .scaleAspectFill
        view.isMuted = true
        view.delegate = context.coordinator
        context.coordinator.livePhoto = livePhoto
        context.coordinator.motionEnabled = motionEnabled
        if motionEnabled {
            view.startPlayback(with: .full)
        }
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        let coordinator = context.coordinator
        let changed = coordinator.livePhoto !== livePhoto
        if changed {
            view.livePhoto = livePhoto
            coordinator.livePhoto = livePhoto
        }

        let action = LivePhotoPlaybackPolicy.action(
            livePhotoChanged: changed,
            motionEnabled: motionEnabled,
            wasMotionEnabled: coordinator.motionEnabled
        )
        coordinator.motionEnabled = motionEnabled

        switch action {
        case .start:
            view.startPlayback(with: .full)
        case .stop:
            view.stopPlayback()
        case .none:
            break
        }
    }

    static func dismantleUIView(_ view: PHLivePhotoView, coordinator: Coordinator) {
        coordinator.motionEnabled = false
        view.stopPlayback()
        view.delegate = nil
    }

    final class Coordinator: NSObject, PHLivePhotoViewDelegate {
        var livePhoto: PHLivePhoto?
        var motionEnabled = false

        func livePhotoView(
            _ livePhotoView: PHLivePhotoView,
            didEndPlaybackWith playbackStyle: PHLivePhotoViewPlaybackStyle
        ) {
            guard motionEnabled, playbackStyle == .full else { return }
            DispatchQueue.main.async { [weak self, weak livePhotoView] in
                guard let self, self.motionEnabled, let livePhotoView else { return }
                livePhotoView.startPlayback(with: .full)
            }
        }
    }
}

private struct CustomBackgroundImage: View {
    let data: Data
    let motionEnabled: Bool
    @State private var shifted = false

    var body: some View {
        if let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .scaleEffect(motionEnabled && shifted ? 1.06 : 1.0)
                .overlay(Color.black.opacity(0.35))
                .onAppear {
                    guard motionEnabled else { return }
                    withAnimation(.easeInOut(duration: 12).repeatForever(autoreverses: true)) {
                        shifted = true
                    }
                }
        }
    }
}

private struct CoastSilhouette: View {
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let width = proxy.size.width
                let height = proxy.size.height
                path.move(to: CGPoint(x: 0, y: height * 0.68))
                path.addLine(to: CGPoint(x: width * 0.18, y: height * 0.47))
                path.addLine(to: CGPoint(x: width * 0.34, y: height * 0.62))
                path.addLine(to: CGPoint(x: width * 0.51, y: height * 0.39))
                path.addLine(to: CGPoint(x: width * 0.68, y: height * 0.60))
                path.addLine(to: CGPoint(x: width * 0.84, y: height * 0.48))
                path.addLine(to: CGPoint(x: width, y: height * 0.61))
                path.addLine(to: CGPoint(x: width, y: height))
                path.addLine(to: CGPoint(x: 0, y: height))
                path.closeSubpath()
            }
            .fill(Color.black.opacity(0.72))
        }
        .blur(radius: 1)
    }
}

private struct ForestSilhouette: View {
    var body: some View {
        Canvas { context, size in
            let colors = [Color(red: 0.16, green: 0.28, blue: 0.24), Color.black]
            for index in 0..<14 {
                let x = size.width * CGFloat(index) / 13
                let height = size.height * (0.28 + CGFloat((index * 17) % 7) / 20)
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + 28, y: size.height - height))
                path.addLine(to: CGPoint(x: x + 56, y: size.height))
                context.fill(path, with: .color(colors[index % colors.count].opacity(0.58)))
            }
        }
        .blur(radius: 2)
    }
}
