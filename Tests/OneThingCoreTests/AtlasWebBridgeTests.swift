import AppKit
import SwiftUI
import WebKit
import XCTest
@testable import OneThingCore

final class AtlasWebBridgeTests:XCTestCase {
    func testPayloadPreservesIdentitiesCoordinatesAndExcludesUnplacedAchievements() throws {
        var world=AchievementAtlas.initial()
        let domain=world.activeDomain,point=AtlasDomainGeometry.snap(domain.center,inside:domain)
        let goal=world.addMilestone(title:"测试目标",steps:15,kind:.academyHall,at:point,domain:domain)
        let pending=try world.recordAchievement("未放置成绩")
        let payload=AtlasBridgeWorld(world:world,theme:.night)
        let decoded=try JSONDecoder().decode(AtlasBridgeWorld.self,from:Data(payload.json().utf8))
        XCTAssertEqual(payload,decoded)
        XCTAssertEqual(payload.active,domain.id.uuidString)
        XCTAssertEqual(payload.theme,"night")
        let entity=try XCTUnwrap(payload.domains.flatMap(\.entities).first{$0.id==goal.uuidString})
        XCTAssertEqual(entity.point,[point.x,point.y]);XCTAssertEqual(entity.asset,"clock-tower")
        XCTAssertFalse(payload.domains.flatMap(\.entities).contains{$0.id==pending.uuidString})
        XCTAssertEqual(payload.domains.first?.polygons,domain.landPolygons.map{$0.map{[$0.x,$0.y]}})
        XCTAssertEqual(world.achievements.first?.id,pending)
    }
    func testEventRejectsMalformedPositionAndUnknownEntityType() throws {
        let event=try JSONDecoder().decode(AtlasBridgeEvent.self,from:Data(#"{"event":"mapClick","point":[1],"id":"invalid","type":"other"}"#.utf8))
        XCTAssertNil(event.atlasPoint);XCTAssertNil(event.entity)
    }
    @MainActor func testRealOfflineWKWebViewSyncSelectionPlacementAndReload() async throws {
        _ = NSApplication.shared
        let file=FileManager.default.temporaryDirectory.appendingPathComponent("atlas-web-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:file)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:file),automaticallyTick:false)
        let domain=store.achievementAtlas.activeDomain,point=AtlasDomainGeometry.snap(domain.center,inside:domain)
        var goal:UUID?
        try store.updateAchievementAtlas{goal=$0.addMilestone(title:"桥接目标",steps:15,kind:.academyHall,at:point,domain:domain)}
        var events:[AtlasBridgeEvent]=[]
        let root=LittleCityAtlasWebView(world:store.achievementAtlas,theme:.day,camera:AtlasCamera(center:point,zoom:1.2),onEvent:{events.append($0)})
        let hosting=NSHostingView(rootView:root)
        let window=NSWindow(contentRect:NSRect(x:-3000,y:100,width:800,height:600),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=hosting;window.orderFront(nil)
        defer{window.close()}
        func webView(_ view:NSView)->WKWebView? {if let w=view as? WKWebView{return w};return view.subviews.compactMap{webView($0)}.first}
        var web:WKWebView?
        for _ in 0..<150 {web=webView(hosting);if web != nil && events.contains(where:{$0.event=="synced"}){break};try await Task.sleep(nanoseconds:100_000_000)}
        let view=try XCTUnwrap(web)
        XCTAssertTrue(events.contains{$0.event=="ready"});XCTAssertTrue(events.contains{$0.event=="synced"})
        try await Task.sleep(nanoseconds:500_000_000)
        func evaluate(_ script:String) async throws -> Any {return try await withCheckedThrowingContinuation{continuation in view.evaluateJavaScript(script){value,error in if let error{continuation.resume(throwing:error)}else{continuation.resume(returning:value ?? NSNull())}}}}
        let raw=try await evaluate("window.__atlas.inspect()")
        let inspect=try XCTUnwrap(raw as? [String:Any])
        XCTAssertEqual(inspect["canvases"] as? Int,1);XCTAssertGreaterThan(inspect["frames"] as? Int ?? 0,0)
        let entities=try XCTUnwrap(inspect["entities"] as? [[String:Any]])
        let selected=try XCTUnwrap(entities.first{$0["id"] as? String==goal?.uuidString})
        let screen=try XCTUnwrap(selected["screen"] as? [Double])
        func click(_ p:[Double]) async throws { _ = try await evaluate("for(const type of ['pointerdown','pointerup'])document.querySelector('canvas').dispatchEvent(new PointerEvent(type,{clientX:\(p[0]),clientY:\(p[1]),pointerId:1,bubbles:true}));true") }
        try await click(screen)
        try await Task.sleep(nanoseconds:100_000_000)
        XCTAssertEqual(events.last(where:{$0.event=="select"})?.entity?.id,goal)
        _ = try await evaluate(#"window.__atlas.invoke('{"cmd":"setPlacement","enabled":true}')"#)
        let land=try XCTUnwrap(inspect["land"] as? [[String:Any]])
        let sample=try XCTUnwrap(land.first {s in guard let p=s["point"] as? [Double],let xy=s["screen"] as? [Double] else{return false};return xy[0]>10 && xy[0]<790 && xy[1]>10 && xy[1]<590 && hypot(p[0]-point.x,p[1]-point.y)>90 && store.achievementAtlas.achievementPlacementIssue(at:AtlasPoint(x:p[0],y:p[1]),kind:.academyHall)==nil})
        try await click(try XCTUnwrap(sample["screen"] as? [Double]))
        try await Task.sleep(nanoseconds:100_000_000)
        let clicked=try XCTUnwrap(events.last(where:{$0.event=="mapClick"})?.atlasPoint)
        var created:UUID?
        try store.updateAchievementAtlas{created=try $0.placeCheckpoint(title:"离线里程碑",at:clicked)}
        let reloaded=try FocusStore(persistence:PersistenceManager(fileURL:file),automaticallyTick:false)
        XCTAssertTrue(reloaded.achievementAtlas.checkpoints.contains{$0.id==created && $0.position.distance(to:clicked)<0.001})
        hosting.rootView=LittleCityAtlasWebView(world:reloaded.achievementAtlas,theme:.night,camera:AtlasCamera(center:clicked,zoom:3),onEvent:{events.append($0)})
        try await Task.sleep(nanoseconds:300_000_000)
        let after=try await evaluate("window.__atlas.inspect().entities.map(e=>e.id)") as? [String]
        XCTAssertTrue(after?.contains(created!.uuidString)==true)
        if let path=ProcessInfo.processInfo.environment["ATLAS_CAPTURE"] {
            let image:NSImage=try await withCheckedThrowingContinuation{continuation in view.takeSnapshot(with:nil){image,error in if let image{continuation.resume(returning:image)}else{continuation.resume(throwing:error ?? CocoaError(.fileReadUnknown))}}}
            let bitmap=NSBitmapImageRep(cgImage:try XCTUnwrap(image.cgImage(forProposedRect:nil,context:nil,hints:nil)))
            try XCTUnwrap(bitmap.representation(using:.png,properties:[:])).write(to:URL(fileURLWithPath:path))
        }

        try store.updateAchievementAtlas{$0.checkpoints.removeAll{$0.id==created}}
        hosting.rootView=LittleCityAtlasWebView(world:store.achievementAtlas,theme:.night,camera:AtlasCamera(center:clicked,zoom:3),onEvent:{events.append($0)})
        try await Task.sleep(nanoseconds:300_000_000)
        let deleted=try await evaluate("window.__atlas.inspect().entities.map(e=>e.id)") as? [String]
        XCTAssertFalse(deleted?.contains(created!.uuidString)==true)
        XCTAssertFalse(events.contains{$0.event=="error"},events.compactMap(\.message).joined(separator:"\n"))
    }
}
