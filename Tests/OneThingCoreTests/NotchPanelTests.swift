import AppKit
import XCTest
@testable import OneThingCore

final class NotchPanelTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    @MainActor
    func testPanelAndHostingRemainTransparentWithOnlySystemShadow() throws {
        let (_, controller) = try makeController()
        defer { controller.panel.close() }
        let panel = controller.panel
        let hostingView = try XCTUnwrap(panel.contentView)
        let layer = try XCTUnwrap(hostingView.layer)

        XCTAssertFalse(panel.isOpaque)
        XCTAssertEqual(panel.backgroundColor.alphaComponent, 0)
        XCTAssertTrue(panel.hasShadow)
        XCTAssertFalse(hostingView.isOpaque)
        XCTAssertFalse(layer.isOpaque)
        XCTAssertEqual(try XCTUnwrap(layer.backgroundColor).alpha, 0)
        XCTAssertFalse(panel.isVisible)
    }

    @MainActor
    func testHostingSizeMatchesContentWithoutArtificialShadowMargins() async throws {
        let (store, controller) = try makeController()
        defer { controller.panel.close() }
        let hostingView = try XCTUnwrap(controller.panel.contentView)
        try store.addTask(title: "第一件事", plannedSeconds: 60)
        let collapsed = try await waitForSize(of: hostingView) { $0.width == 376 && $0.height == 97 }
        XCTAssertEqual(collapsed.width,376)
        XCTAssertEqual(collapsed.height,97)

        store.isExpanded = true
        let expanded = try await waitForSize(of: hostingView) { $0.width == 376 && $0.height > collapsed.height }
        XCTAssertEqual(expanded.width,376)
        try store.addTask(title: "第二件事", plannedSeconds: 120)
        let withMoreTasks = try await waitForSize(of: hostingView) { $0 == expanded }
        XCTAssertEqual(withMoreTasks,expanded,"The deck scrolls rather than growing with the queue")

        store.isExpanded = false
        let collapsedAgain = try await waitForSize(of: hostingView) { $0 == collapsed }
        XCTAssertEqual(collapsedAgain, collapsed)
        XCTAssertFalse(controller.panel.isVisible)
    }

    @MainActor
    func testOffscreenBitmapHasTransparentEdgesAndHIGTranslucentParchment() async throws {
        let (_, controller) = try makeController()
        defer { controller.panel.close() }
        let hostingView = try XCTUnwrap(controller.panel.contentView)
        let size = try await waitForSize(of: hostingView) { $0.width == 376 && $0.height == 97 }
        hostingView.setFrameSize(size)
        hostingView.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds))
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)

        func color(x: CGFloat, y: CGFloat) throws -> NSColor {
            let pixelX = min(bitmap.pixelsWide - 1, Int(x / size.width * CGFloat(bitmap.pixelsWide)))
            let pixelY = min(bitmap.pixelsHigh - 1, Int(y / size.height * CGFloat(bitmap.pixelsHigh)))
            return try XCTUnwrap(bitmap.colorAt(x: pixelX, y: pixelY)?.usingColorSpace(.deviceRGB))
        }

        // Only the two lower corners are rounded; the top attaches to the notch.
        // One bitmap edge must be transparent at both sides, regardless of row orientation.
        for x:CGFloat in [1,size.width-2] {
            let edges=try [color(x:x,y:1),color(x:x,y:size.height-2)]
            XCTAssertLessThanOrEqual(edges.map(\.alphaComponent).min()!,1/255)
        }
        let capsule=try color(x:size.width/2,y:60)
        XCTAssertGreaterThanOrEqual(capsule.alphaComponent,0.93)
        XCTAssertGreaterThan(capsule.redComponent,0.65)
        XCTAssertFalse(controller.panel.isVisible)
    }

    @MainActor
    private func makeController() throws -> (FocusStore, NotchPanelController) {
        _ = NSApplication.shared
        let persistence = try PersistenceManager(fileURL: directory.appendingPathComponent("data.json"))
        let store = try FocusStore(persistence: persistence, playReminder: {}, automaticallyTick: false)
        return (store, NotchPanelController(store: store))
    }

    @MainActor
    private func waitForSize(of view: NSView, matching predicate: (NSSize) -> Bool) async throws -> NSSize {
        for _ in 0..<100 {
            view.layoutSubtreeIfNeeded()
            let size = view.intrinsicContentSize
            if predicate(size) { return size }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("Hosting layout did not reach the expected size: \(view.intrinsicContentSize)")
        return view.intrinsicContentSize
    }
}
