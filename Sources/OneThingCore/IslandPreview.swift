import Observation
import SwiftUI

@MainActor
@Observable
final class IslandPreviewSession {
    private final class Clock {
        var date: Date
        init(date: Date) { self.date = date }
    }

    private(set) var store: FocusStore
    var speed: Double = 1
    @ObservationIgnored private let clock: Clock
    @ObservationIgnored private let persistence: PersistenceManager
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let referenceDate: Date

    init(initialState: FocusAppState = .focusing, expanded: Bool = false) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("OneThingPreview-\(UUID().uuidString)", isDirectory: true)
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let referenceDate = Calendar.current.startOfDay(for: Date()).addingTimeInterval(3 * 3600 + 16 * 60)
        let clock = Clock(date: referenceDate.addingTimeInterval(-3240))
        try persistence.save(Self.seedData(relativeTo: referenceDate))
        self.directory = directory
        self.persistence = persistence
        self.referenceDate = referenceDate
        self.clock = clock
        store = try FocusStore(persistence: persistence, now: { clock.date }, playReminder: {}, automaticallyTick: false)
        configure(initialState: initialState, expanded: expanded)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    func reset(initialState: FocusAppState = .focusing, expanded: Bool = false) throws {
        try persistence.save(Self.seedData(relativeTo: referenceDate))
        clock.date = referenceDate.addingTimeInterval(-3240)
        store = try FocusStore(persistence: persistence, now: { [clock] in clock.date }, playReminder: {}, automaticallyTick: false)
        speed = 1
        configure(initialState: initialState, expanded: expanded)
    }

    func advance(_ seconds: TimeInterval) {
        clock.date.addTimeInterval(max(0, seconds))
        store.refresh()
    }

    func jump80() throws {
        try restartActiveTask(at: 0.8)
    }

    func timeup() throws {
        try restartActiveTask(at: 1)
    }

    private func configure(initialState: FocusAppState, expanded: Bool) {
        if initialState != .idle, let task = store.tasks.first {
            store.startTask(id: task.id)
            advance(initialState == .timeUp || initialState == .overtime ? 7200 : 3240)
            switch initialState {
            case .paused: store.pause()
            case .overtime:
                store.continueOvertime()
                advance(192)
            case .feedback: store.interruptForFeedback()
            default: break
            }
        }
        store.isExpanded = expanded || initialState == .timeUp || initialState == .feedback
    }

    private func restartActiveTask(at progress: Double) throws {
        let selected = store.activeTask ?? store.tasks.first
            ?? FocusTask(title: "打磨 One Thing 交互原型", plannedSeconds: 7200)
        let expanded = store.isExpanded
        let tasks = [selected] + store.tasks.filter { $0.id != selected.id }
        try persistence.save(StoredData(tasks: tasks, history: store.history))
        let replacement = try FocusStore(persistence: persistence, now: { [clock] in clock.date }, playReminder: {}, automaticallyTick: false)
        replacement.startTask(id: selected.id)
        store = replacement
        advance(Double(selected.plannedSeconds) * progress)
        store.isExpanded = expanded || store.appState == .timeUp
    }

    private static func seedData(relativeTo date: Date) -> StoredData {
        let finishedAt = Calendar.current.startOfDay(for: date).addingTimeInterval(100 * 60)
        return StoredData(
            tasks: [
                FocusTask(title: "打磨 One Thing 交互原型", plannedSeconds: 120 * 60),
                FocusTask(title: "编写 SwiftUI 悬浮窗口控制器", plannedSeconds: 60 * 60),
                FocusTask(title: "补充 XCTest 计时器单元测试", plannedSeconds: 45 * 60),
                FocusTask(title: "整理发布清单与图标细节", plannedSeconds: 25 * 60)
            ],
            history: [FocusRecord(
                id: UUID(), task: FocusTask(title: "确定灵动岛视觉与动效规范", plannedSeconds: 60 * 60),
                startedAt: finishedAt.addingTimeInterval(-58 * 60), endedAt: finishedAt,
                focusedSeconds: 58 * 60, overtimeSeconds: 0, tags: [],
                notes: "收敛了所有多余文案，纯黑胶囊配合 6 色彩虹质感刚刚好。"
            )]
        )
    }
}

@MainActor
public struct OneThingPreviewRoot: View {
    @State private var session: IslandPreviewSession?
    private let setupError: String?

    public init() {
        do {
            _session = State(initialValue: try IslandPreviewSession())
            setupError = nil
        } catch {
            _session = State(initialValue: nil)
            setupError = error.localizedDescription
        }
    }

    public var body: some View {
        Group {
            if let session {
                IslandPreviewScene(session: session)
            } else {
                Text(setupError ?? "无法创建演示数据。")
                    .padding(24)
            }
        }
        .preferredColorScheme(.dark)
    }
}

@MainActor
private struct IslandPreviewScene: View {
    let session: IslandPreviewSession
    @State private var menuBarMode = false
    @State private var actionError: String?

    private var mustStayExpanded: Bool {
        session.store.appState == .timeUp || session.store.appState == .feedback
    }

    var body: some View {
        ZStack(alignment: .top) {
            PreviewWallpaper()
                .contentShape(Rectangle())
                .onTapGesture {
                    if !mustStayExpanded { session.store.isExpanded = false }
                }

            menuBar

            if menuBarMode {
                if session.store.isExpanded || mustStayExpanded {
                    HStack {
                        Spacer()
                        IslandView(store: session.store, presentation: .menuBar)
                            .id(ObjectIdentifier(session.store))
                    }
                    .padding(.top, 34)
                    .padding(.trailing, 16)
                }
            } else {
                IslandView(store: session.store)
                    .id(ObjectIdentifier(session.store))
            }

            VStack {
                Spacer()
                demoControls.padding(.bottom, 20)
            }
            .allowsHitTesting(true)
        }
        .ignoresSafeArea()
        .alert("演示数据未能保存", isPresented: Binding(
            get: { actionError != nil }, set: { if !$0 { actionError = nil } }
        )) {
            Button("好") { actionError = nil }
        } message: {
            Text(actionError ?? "")
        }
        .task {
            var previous = Date()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(100)) }
                catch { return }
                let current = Date()
                session.advance(current.timeIntervalSince(previous) * session.speed)
                previous = current
            }
        }
    }

    private var menuBar: some View {
        HStack(spacing: 16) {
            Image(systemName: "apple.logo").font(.system(size: 13))
            Text("One Thing").fontWeight(.semibold)
            ForEach(["文件", "编辑", "窗口"], id: \.self) { item in
                Text(item).foregroundStyle(Color.white.opacity(0.72))
            }
            Spacer()
            if menuBarMode {
                Button {
                    session.store.isExpanded = mustStayExpanded || !session.store.isExpanded
                } label: {
                    HStack(spacing: 6) {
                        PixelCatUFOView(state: session.store.appState, pixelSize: 1)
                        Text(session.store.appState == .idle ? "—" : session.store.timerText)
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(session.store.appState == .overtime || session.store.appState == .timeUp
                                ? Color(red: 1, green: 159 / 255, blue: 10 / 255) : Color.white)
                    }
                    .padding(.leading, 5)
                    .padding(.trailing, 8)
                    .frame(height: 20)
                    .background(.white.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("展开 One Thing")
            }
            HStack(spacing: 12) {
                Image(systemName: "wifi").font(.system(size: 12))
                Image(systemName: "battery.75percent").font(.system(size: 17))
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(context.date, format: .dateTime.weekday(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute())
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                        .font(.system(size: 12, weight: .medium))
                }
            }
            .foregroundStyle(.white.opacity(0.88))
        }
        .font(.system(size: 12.5))
        .foregroundStyle(Color(red: 245 / 255, green: 245 / 255, blue: 247 / 255))
        .padding(.horizontal, 16)
        .frame(height: 28)
        .background(Color(red: 12 / 255, green: 14 / 255, blue: 20 / 255).opacity(0.42))
        .overlay(alignment: .bottom) { Color.white.opacity(0.08).frame(height: 0.5) }
    }

    private var demoControls: some View {
        HStack(spacing: 4) {
            demoButton(menuBarMode ? "菜单栏" : "刘海", active: menuBarMode) {
                menuBarMode.toggle()
                session.store.isExpanded = mustStayExpanded
            }
            demoDivider
            demoButton(session.speed == 1 ? "1x" : "180x", active: session.speed != 1) {
                session.speed = session.speed == 1 ? 180 : 1
            }
            demoDivider
            demoButton("80%") { perform { try session.jump80() } }
            demoButton("到期") { perform { try session.timeup() } }
            demoButton("重置") {
                perform { try session.reset(); menuBarMode = false }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(Color(red: 22 / 255, green: 24 / 255, blue: 32 / 255).opacity(0.56), in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.45), radius: 16, y: 12)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("演示控制")
    }

    private var demoDivider: some View {
        Color.white.opacity(0.14).frame(width: 0.5, height: 14).padding(.horizontal, 2)
    }

    private func demoButton(_ title: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(PreviewButtonStyle(active: active))
    }

    private func perform(_ operation: () throws -> Void) {
        do { try operation() }
        catch { actionError = error.localizedDescription }
    }
}

private struct PreviewButtonStyle: ButtonStyle {
    var active: Bool
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(active || isHovered ? Color.white : Color(red: 235 / 255, green: 235 / 255, blue: 245 / 255).opacity(0.65))
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(.white.opacity(active ? 0.16 : isHovered || configuration.isPressed ? 0.09 : 0), in: Capsule())
            .onHover { isHovered = $0 }
    }
}

private struct PreviewWallpaper: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color(red: 9 / 255, green: 12 / 255, blue: 20 / 255), location: 0),
                    .init(color: Color(red: 13 / 255, green: 17 / 255, blue: 28 / 255), location: 0.52),
                    .init(color: Color(red: 7 / 255, green: 9 / 255, blue: 16 / 255), location: 1)
                ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))
            glow(context, size: size, center: CGPoint(x: 0.5, y: 0.48), radius: CGSize(width: 0.5, height: 0.45),
                 color: Color(red: 22 / 255, green: 42 / 255, blue: 74 / 255).opacity(0.22), stop: 0.7)
            glow(context, size: size, center: CGPoint(x: 0.78, y: 0.82), radius: CGSize(width: 0.65, height: 0.6),
                 color: Color(red: 94 / 255, green: 52 / 255, blue: 148 / 255).opacity(0.2), stop: 0.65)
            glow(context, size: size, center: CGPoint(x: 0.22, y: 0.18), radius: CGSize(width: 0.7, height: 0.55),
                 color: Color(red: 48 / 255, green: 86 / 255, blue: 168 / 255).opacity(0.24), stop: 0.65)
        }
    }

    private func glow(_ context: GraphicsContext, size: CGSize, center: CGPoint, radius: CGSize, color: Color, stop: CGFloat) {
        var layer = context
        layer.translateBy(x: size.width * center.x, y: size.height * center.y)
        layer.scaleBy(x: size.width * radius.width, y: size.height * radius.height)
        layer.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(
            Gradient(stops: [.init(color: color, location: 0), .init(color: .clear, location: stop)]),
            center: .zero, startRadius: 0, endRadius: 1
        ))
    }
}
