import SwiftUI

struct PixelCatUFOView: View {
    let state: FocusAppState
    var pixelSize: Int = 2

    var body:some View {CatSaucerView(state:state).scaleEffect(Double(pixelSize)/2)}
}

// A deterministic 26 × 18 frame; the artwork is drawn entirely in Canvas.
struct PixelCatUFOSprite: View {
    let state: FocusAppState
    let frame: Int
    var pixelSize: Int = 2

    var body: some View {
        let scale = CGFloat(max(1, pixelSize))
        Canvas { context, _ in
            PixelCatUFODrawing.draw(in: &context, origin: .zero, scale: scale,
                                    state: state, frame: max(0, frame))
        }
        .frame(width: 26 * scale, height: 18 * scale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PixelCatUFODrawing.description(for: state))
    }
}

struct UFOTrackView: View {
    let state: FocusAppState
    let progress: Double
    var fixedFrame: Int? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()

    var body: some View {
        Group {
            if let fixedFrame {
                track(frame: max(0, fixedFrame), seconds: Double(max(0, fixedFrame)) * 0.21)
            } else if reduceMotion {
                track(frame: 0, seconds: 0)
            } else {
                TimelineView(.animation) { timeline in
                    let seconds = max(0, timeline.date.timeIntervalSince(startedAt))
                    track(frame: Int(seconds / 0.21), seconds: seconds)
                }
            }
        }
        .frame(minWidth: 240, maxWidth: .infinity)
        .frame(height: 46)
        .background {
            Capsule().fill(
                PixelCatUFODrawing.color(0x07070B)
                    .shadow(.inner(color: .black.opacity(0.95), radius: 10, x: 0, y: 2))
            )
        }
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 1))
        .overlay(Capsule().inset(by: 1).strokeBorder(.white.opacity(0.04), lineWidth: 0.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PixelCatUFODrawing.description(for: state))
        .accessibilityValue("进度 \(Int(clampedProgress * 100))%")
        .allowsHitTesting(false)
    }

    private var clampedProgress: Double { min(1, max(0, progress)) }

    private func track(frame: Int, seconds: Double) -> some View {
        Canvas { context, size in
            let width = floor(size.width)
            let height: CGFloat = 46
            let travel = max(0, width - 16 - 52)
            let x: CGFloat = state == .idle ? 8 : (8 + travel * CGFloat(clampedProgress)).rounded()
            let bob: CGFloat = state == .focusing && !reduceMotion ? (frame % 2 == 0 ? -1 : 1) : 0
            let y = ((height - 36) / 2).rounded() + bob
            let alert = state == .timeUp || state == .overtime

            for star in PixelCatUFODrawing.stars {
                let sx = (star.x * width).rounded()
                let sy = (star.y * height).rounded()
                if state == .idle || sx > x + 52 + 4 {
                    let alpha = ((0.14 + 0.36 * abs(sin(seconds * 1.4 + star.phase))) * 100).rounded() / 100
                    context.fill(Path(CGRect(x: sx, y: sy, width: 2, height: 2)),
                                 with: .color(PixelCatUFODrawing.color(0xF5F5F7, opacity: alpha)),
                                 style: FillStyle(antialiased: false))
                }
            }

            if state != .idle && x > 2 {
                let alpha = state == .paused ? 0.28 : (alert ? 0.72 + 0.20 * sin(seconds * 5) : 0.92)
                let wave = state == .focusing || state == .overtime ? frame % 2 : 0
                let end = x + 6
                for index in 0..<Int(ceil(end / 12)) {
                    let sx = CGFloat(index * 12)
                    let segmentWidth = min(12, end - sx)
                    let dy: CGFloat = (index + wave) % 2 == 0 ? -1 : 1
                    for (stripe, hex) in PixelCatUFODrawing.rainbow.enumerated() {
                        let rect = CGRect(x: sx, y: 16 + CGFloat(stripe * 3) + dy,
                                          width: segmentWidth, height: 3)
                        context.fill(Path(rect), with: .color(PixelCatUFODrawing.color(hex, opacity: alpha)),
                                     style: FillStyle(antialiased: false))
                    }
                }
            }

            if alert {
                let alpha = ((0.14 + 0.14 * sin(seconds * 6)) * 100).rounded() / 100
                let glow = CGRect(x: x + 26 - 22, y: y + 18 - 22, width: 44, height: 44)
                context.fill(Path(ellipseIn: glow),
                             with: .color(PixelCatUFODrawing.color(0xFF9F0A, opacity: alpha)))
            }
            PixelCatUFODrawing.draw(in: &context, origin: CGPoint(x: x, y: y), scale: 2,
                                    state: state, frame: frame)
        }
    }
}

private enum PixelCatUFODrawing {
    static let rainbow: [UInt32] = [0xFF453A, 0xFF9F0A, 0xFFD60A, 0x30D158, 0x64D2FF, 0xBF5AF2]
    static let stars: [(x: CGFloat, y: CGFloat, phase: Double)] = [
        (0.16, 0.26, 0.3), (0.31, 0.74, 1.7), (0.48, 0.22, 2.9),
        (0.64, 0.78, 0.9), (0.79, 0.28, 3.4), (0.91, 0.66, 2.1)
    ]

    static func color(_ hex: UInt32, opacity: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }

    static func description(for state: FocusAppState) -> String {
        switch state {
        case .idle: return "小猫飞碟，待机中"
        case .focusing: return "小猫飞碟，专注中"
        case .paused: return "小猫飞碟，已暂停"
        case .timeUp: return "小猫飞碟，计划时间已到"
        case .overtime: return "小猫飞碟，超时专注中"
        case .feedback: return "小猫飞碟，等待复盘"
        }
    }

    static func draw(in context: inout GraphicsContext, origin: CGPoint, scale: CGFloat,
                     state: FocusAppState, frame: Int) {
        func p(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: Color) {
            let rect = CGRect(x: origin.x + CGFloat(x) * scale, y: origin.y + CGFloat(y) * scale,
                              width: CGFloat(width) * scale, height: CGFloat(height) * scale)
            context.fill(Path(rect), with: .color(color), style: FillStyle(antialiased: false))
        }

        let cycle = frame % 28
        let blink = state == .focusing && cycle == 14
        let happy = state == .focusing && (24...26).contains(cycle)
        let earTwitch = state == .focusing && (cycle == 8 || cycle == 9)
        let alert = state == .timeUp || state == .overtime
        let domeTint = state == .paused ? color(0xB4C3D7, opacity: 0.10) : color(0xAAE1FF, opacity: 0.13)
        let domeRim = state == .paused ? color(0xC8D2E1, opacity: 0.45) : color(0xD7F2FF, opacity: 0.68)
        let fur = color(0xFFF9F0)
        let furShade = color(0xF2E6D6)
        let earPink = color(0xFFA8C0)
        let blush = color(0xFF9EB5)
        let nose = color(0xFF85A1)
        let eye = color(0x141418)

        p(9, 2, 8, 1, domeTint)
        p(7, 3, 12, 1, domeTint)
        p(6, 4, 14, 6, domeTint)
        p(8, 3, 2, 2, fur)
        p(9, 4, 1, 1, earPink)
        p(16, earTwitch ? 2 : 3, 2, 2, fur)
        p(16, earTwitch ? 3 : 4, 1, 1, earPink)
        p(8, 5, 10, 4, fur)
        p(7, 6, 12, 3, fur)
        p(7, 8, 1, 1, furShade)
        p(18, 8, 1, 1, furShade)

        if state == .idle {
            p(9, 7, 2, 1, eye)
            p(15, 7, 2, 1, eye)
            let bob = frame % 2
            p(21, 2 - bob, 2, 1, color(0xEBEBF5, opacity: 0.55))
            p(21, 3 - bob, 1, 1, color(0xEBEBF5, opacity: 0.55))
            p(21, 4 - bob, 2, 1, color(0xEBEBF5, opacity: 0.55))
            p(24, 1 + bob, 2, 1, color(0xEBEBF5, opacity: 0.30))
        } else if happy {
            p(9, 6, 2, 1, eye)
            p(8, 7, 1, 1, eye)
            p(11, 7, 1, 1, eye)
            p(15, 6, 2, 1, eye)
            p(14, 7, 1, 1, eye)
            p(17, 7, 1, 1, eye)
        } else if blink {
            p(9, 7, 2, 1, eye)
            p(15, 7, 2, 1, eye)
        } else if alert && frame % 4 == 0 {
            p(9, 6, 2, 1, eye)
            p(15, 6, 2, 1, eye)
        } else {
            p(9, 6, 2, 2, eye)
            p(15, 6, 2, 2, eye)
            p(9, 6, 1, 1, .white)
            p(15, 6, 1, 1, .white)
        }
        p(7, 7, 2, 1, blush)
        p(17, 7, 2, 1, blush)
        p(12, 7, 2, 1, nose)
        p(9, 9, 8, 1, fur)

        p(9, 1, 8, 1, domeRim)
        p(7, 2, 2, 1, domeRim)
        p(17, 2, 2, 1, domeRim)
        p(6, 3, 1, 1, domeRim)
        p(19, 3, 1, 1, domeRim)
        p(5, 4, 1, 6, domeRim)
        p(20, 4, 1, 6, domeRim)
        p(7, 3, 1, 1, .white)
        p(6, 4, 1, 2, .white.opacity(0.78))

        p(4, 10, 18, 1, color(0xD1D1D6))
        p(6, 10, 14, 1, color(0x48484A))
        p(9, 10, 2, 1, .white)
        p(15, 10, 2, 1, .white)
        p(2, 11, 22, 1, color(0xE5E5EA))
        p(4, 11, 6, 1, color(0xF5F5F7))
        p(0, 12, 26, 1, color(0xAEAEB2))

        let lights: [UInt32]
        if state == .paused || state == .idle {
            lights = [0x48484A, 0x636366, 0x48484A, 0x636366, 0x48484A]
        } else if alert {
            lights = frame % 2 == 0
                ? [0xFF9F0A, 0xFFD60A, 0xFF9F0A, 0xFFD60A, 0xFF9F0A]
                : [0xFFD60A, 0xFF9F0A, 0xFFD60A, 0xFF9F0A, 0xFFD60A]
        } else {
            let gems: [UInt32] = [0xFF453A, 0xFFD60A, 0x30D158, 0x64D2FF, 0xBF5AF2]
            lights = (0..<5).map { gems[($0 + frame % 5) % 5] }
        }
        for (index, x) in [3, 8, 12, 16, 21].enumerated() {
            p(x, 12, 2, 1, color(lights[index]))
        }
        p(2, 13, 22, 1, color(0x8E8E93))
        p(5, 14, 16, 1, color(0x636366))
        p(9, 15, 8, 1, color(0x3A3A3C))
        if state == .focusing {
            p(11, 16, 4, 1, color(0x64D2FF, opacity: frame % 2 == 0 ? 0.55 : 0.25))
        } else if alert {
            p(11, 16, 4, 1, frame % 2 == 0
              ? color(0xFF9F0A, opacity: 0.75) : color(0xFFD60A, opacity: 0.35))
        }
    }
}

#if DEBUG
struct PixelCatUFOView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            UFOTrackView(state: .idle, progress: 0)
            UFOTrackView(state: .focusing, progress: 0.42)
            UFOTrackView(state: .paused, progress: 0.42)
            UFOTrackView(state: .timeUp, progress: 1)
            UFOTrackView(state: .overtime, progress: 1)
            HStack(spacing: 24) {
                ForEach([0, 8, 14, 24], id: \.self) { frame in
                    PixelCatUFOSprite(state: .focusing, frame: frame, pixelSize: 4)
                }
            }
        }
        .padding(24)
        .frame(width: 420)
        .background(Color.black)
        .previewDisplayName("HTML 参考 · 26×18 小猫飞碟")
    }
}
#endif
