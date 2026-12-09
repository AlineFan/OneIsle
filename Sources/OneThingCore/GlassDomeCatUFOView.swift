import AppKit
import SwiftUI

/// 玻璃罩红围巾白猫飞碟的五态（原画透明 PNG，全部面朝右、无彩虹）。
/// `.offroad` 资产已随包发布，当前应用状态机尚未产生该状态。
enum CatUFOState: Equatable {
    case focusing, idle, paused, overtime, offroad

    init(_ appState: FocusAppState) {
        switch appState {
        case .focusing: self = .focusing
        case .idle, .feedback: self = .idle
        case .paused: self = .paused
        case .timeUp, .overtime: self = .overtime
        }
    }

    var imageName: String {
        switch self {
        case .focusing: return "cat_ufo_focusing"
        case .idle: return "cat_ufo_idle"
        case .paused: return "cat_ufo_paused"
        case .overtime: return "cat_ufo_overtime"
        case .offroad: return "cat_ufo_offroad"
        }
    }
}

enum CatUFOImages {
    private static var cache: [CatUFOState: NSImage] = [:]
    static func image(for state: CatUFOState) -> NSImage {
        if let cached = cache[state] { return cached }
        #if SWIFT_PACKAGE
        let image = Bundle.module.image(forResource: state.imageName) ?? Bundle.main.image(forResource: state.imageName) ?? NSImage()
        #else
        let image = Bundle.main.image(forResource: state.imageName) ?? NSImage()
        #endif
        cache[state] = image
        return image
    }
}

/// 统一的小猫飞碟组件：五态图像切换 + TimelineView 微动效。
/// 原画内容纵横比约 143:154（429x462 @3x，offroad 为 193:154），视图按 47:51 等比容纳。
struct GlassDomeCatUFOView: View {
    let state: CatUFOState
    var isNight = false
    var fixedTime: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let fixedTime { art(time: fixedTime) }
            else {
                TimelineView(.animation(minimumInterval: 0.05, paused: reduceMotion || state == .paused)) { timeline in
                    art(time: reduceMotion || state == .paused ? 0 : timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("小猫驾驶的 Little City 飞碟"))
        .allowsHitTesting(false)
    }

    private func art(time t: Double) -> some View {
        let motion = CatUFOMotion(state: state, time: t)
        return GeometryReader { geometry in
            ZStack {
                Image(nsImage: CatUFOImages.image(for: state))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .id(state)
                    .transition(.opacity)
                if isNight { nightGlow(in: geometry.size) }
                if state == .overtime { alertPulse(in: geometry.size, time: t) }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .opacity(state == .idle ? 0.92 : 1)
        .saturation(state == .idle ? 0.92 : 1)
        .rotationEffect(.degrees(motion.rotation))
        .offset(x: motion.dx, y: motion.dy)
        .animation(.easeInOut(duration: 0.22), value: state)
    }

    /// 月夜模式：玻璃罩内的暖黄小夜灯。罩体中心约为画面 (50%, 47%)。
    private func nightGlow(in size: CGSize) -> some View {
        RadialGradient(colors: [Color(red: 1, green: 0.85, blue: 0.5).opacity(0.4), .clear],
                       center: .center, startRadius: 0, endRadius: size.width * 0.3)
            .frame(width: size.width * 0.6, height: size.width * 0.6)
            .position(x: size.width * 0.5, y: size.height * 0.47)
            .allowsHitTesting(false)
    }

    /// 超时警报：罩顶的暖红脉冲微光，与抖动同频。
    private func alertPulse(in size: CGSize, time t: Double) -> some View {
        let pulse = 0.3 + 0.3 * (0.5 + 0.5 * sin(2 * .pi * t / 0.45))
        return RadialGradient(colors: [Color(red: 1, green: 0.36, blue: 0.29).opacity(pulse), .clear],
                              center: .center, startRadius: 0, endRadius: size.width * 0.24)
            .frame(width: size.width * 0.48, height: size.width * 0.48)
            .position(x: size.width * 0.5, y: size.height * 0.16)
            .allowsHitTesting(false)
    }
}

private struct CatUFOMotion {
    var dx = 0.0, dy = 0.0, rotation = 0.0

    init(state: CatUFOState, time t: Double) {
        switch state {
        case .focusing:
            let phase = 2 * Double.pi * t / 2.2
            dy = -sin(phase) * 2.0
            rotation = sin(phase - .pi / 2) * 1.8
        case .idle:
            let phase = 2 * Double.pi * t / 3.6
            dy = sin(phase) * 1.0
            rotation = sin(phase + .pi / 2) * 1.0
        case .paused:
            break
        case .overtime:
            let phase = 2 * Double.pi * t / 0.45
            dx = sin(phase) * 1.5
            dy = -abs(sin(phase)) * 1.0
            rotation = sin(phase) * 1.5
        case .offroad:
            let surge = 0.5 - 0.5 * cos(2 * Double.pi * t / 0.85)
            dx = surge * 3.0
            dy = -surge * 2.5
            rotation = surge * 2.0
        }
    }
}
