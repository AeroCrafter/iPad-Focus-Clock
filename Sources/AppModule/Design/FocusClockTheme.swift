import SwiftUI
import FocusClockCore
import UIKit
@preconcurrency import Photos
@preconcurrency import PhotosUI

enum FocusClockTheme {
    static let background = Color(red: 0.025, green: 0.032, blue: 0.043)
    static let surface = Color(red: 0.075, green: 0.09, blue: 0.115)
    static let surfaceRaised = Color(red: 0.11, green: 0.13, blue: 0.16)
    static let secondarySurface = Color(red: 0.15, green: 0.17, blue: 0.21)
    static let accent = Color(red: 0.45, green: 0.70, blue: 0.98)
    static let accentSoft = Color(red: 0.34, green: 0.56, blue: 0.84)
    static let warm = Color(red: 0.98, green: 0.72, blue: 0.48)
    static let mint = Color(red: 0.40, green: 0.90, blue: 0.72)
    static let coral = Color(red: 1.0, green: 0.40, blue: 0.36)
    static let secondaryText = Color.white.opacity(0.66)
    static let faintText = Color.white.opacity(0.42)
    static let hairline = Color.white.opacity(0.11)

    static let pageGradient = LinearGradient(
        colors: [
            Color(red: 0.055, green: 0.075, blue: 0.11),
            background,
            Color(red: 0.008, green: 0.01, blue: 0.016)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct FocusPageBackground: View {
    var body: some View {
        ZStack {
            FocusClockTheme.pageGradient

            Circle()
                .fill(FocusClockTheme.accent.opacity(0.12))
                .frame(width: 520, height: 520)
                .blur(radius: 90)
                .offset(x: -320, y: -330)

            Circle()
                .fill(FocusClockTheme.warm.opacity(0.055))
                .frame(width: 460, height: 460)
                .blur(radius: 110)
                .offset(x: 340, y: 100)
        }
        .ignoresSafeArea()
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
        .focusGlassButton()
        .accessibilityLabel(title)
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

    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.livePhoto = livePhoto
        view.contentMode = .scaleAspectFill
        view.isMuted = true
        return view
    }

    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        view.livePhoto = livePhoto
        if motionEnabled {
            view.startPlayback(with: .hint)
        } else {
            view.stopPlayback()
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
