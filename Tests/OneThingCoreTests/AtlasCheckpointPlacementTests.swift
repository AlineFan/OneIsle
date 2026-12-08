import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class AtlasCheckpointPlacementTests:XCTestCase {
    @MainActor func testRestoredTreesKeepTheirGroundAnchor() throws {
        for pine in [true,false] {
            let content=Canvas {c,_ in ReferenceTreeArt.draw(at:CGPoint(x:50,y:80),pine:pine,night:false,context:&c)}.frame(width:100,height:100)
            let bitmap=NSBitmapImageRep(cgImage:try XCTUnwrap(ImageRenderer(content:content).cgImage))
            var xs:[Int]=[],ys:[Int]=[]
            for y in 0..<100 {for x in 0..<100 where (bitmap.colorAt(x:x,y:y)?.alphaComponent ?? 0)>0.1 {xs.append(x);ys.append(y)}}
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(xs.min()),28)
            XCTAssertLessThanOrEqual(try XCTUnwrap(xs.max()),72)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ys.min()),25)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ys.max()),78)
            XCTAssertLessThanOrEqual(try XCTUnwrap(ys.max()),81)
        }
    }
    @MainActor func testClickingOtherDomainsLandAtThreeTimesZoomPlacesAndReloads() throws {
        _ = NSApplication.shared
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("checkpoint-click-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let original=store.achievementAtlas.activeDomainID,other=store.achievementAtlas.domains[1]
        let p=AtlasDomainGeometry.snap(other.center,inside:other)
        var before=store.achievementAtlas
        XCTAssertThrowsError(try before.saveCheckpoint(id:nil,title:"阶段完成",at:p,domainID:original))
        let size=CGSize(width:880,height:560),camera=AtlasCamera(center:p,zoom:3)
        let surface=AtlasPointerSurface.Surface(frame:NSRect(origin:.zero,size:size))
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=surface
        defer{window.close()}
        var created:UUID?,failure:Error?
        surface.handlers=AtlasPointerSurface(onTap:{screen in
            do {try store.updateAchievementAtlas{created=try $0.placeCheckpoint(title:"阶段完成",at:camera.world(screen,size:size))}}
            catch{failure=error}
        },onDrag:{_,_ in XCTFail("Click should not drag")},onZoom:{_,_ in},onHover:{_ in})
        let location=surface.convert(camera.screen(p,size:size),to:nil)
        for type:NSEvent.EventType in [.leftMouseDown,.leftMouseUp] {
            let event=try XCTUnwrap(NSEvent.mouseEvent(with:type,location:location,modifierFlags:[],timestamp:0,windowNumber:window.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1))
            if type == .leftMouseDown {surface.mouseDown(with:event)} else {surface.mouseUp(with:event)}
        }
        XCTAssertNil(failure)
        let id=try XCTUnwrap(created),marker=try XCTUnwrap(store.achievementAtlas.checkpoints.first)
        XCTAssertEqual(marker.domainID,other.id);XCTAssertEqual(store.achievementAtlas.activeDomainID,other.id)
        XCTAssertEqual(marker.position.x,p.x,accuracy:0.001);XCTAssertEqual(marker.position.y,p.y,accuracy:0.001)
        XCTAssertEqual(store.achievementAtlas.hit(p,zoom:3),AtlasEntity(kind:.checkpoint,id:id))
        let reloaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(reloaded.achievementAtlas.checkpoints,[marker])
        XCTAssertEqual(reloaded.achievementAtlas.activeDomainID,other.id)
    }
    func testCheckpointFitsNarrowLandWithoutRequiringAHallFootprint() throws {
        var world=AchievementAtlas.initial()
        let domain=MapDomain(id:UUID(),name:"狭长陆地",accent:0x7FA372,center:AtlasPoint(x:0,y:0),radiusX:26,radiusY:100,seed:107,outline:[AtlasPoint(x:-26,y:-100),AtlasPoint(x:26,y:-100),AtlasPoint(x:26,y:100),AtlasPoint(x:-26,y:100)])
        world.domains=[domain];world.activeDomainID=domain.id;world.milestones=[];world.achievements=[];world.checkpoints=[];world.city=[]
        let point=AtlasPoint(x:0,y:0)
        XCTAssertNotNil(world.achievementPlacementIssue(at:point,kind:.academyHall))
        XCTAssertEqual(world.achievementPlacementIssue(at:AtlasPoint(x:24,y:60),kind:.lighthouse)?.errorDescription,"此处靠近岸边，空间不足，请稍向陆地内侧移动。")
        let id=try world.placeCheckpoint(title:"阶段发布",at:point)
        XCTAssertEqual(world.checkpoints.first?.id,id)
        XCTAssertEqual(world.checkpoints.first?.position,point)
        XCTAssertEqual(world.checkpoints.first?.domainID,domain.id)
        let restored=try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(world))
        XCTAssertEqual(restored.checkpoints,world.checkpoints)
    }
    func testInvalidWaterAndOccupiedLandDoNotChangeSelectionOrMarkers() throws {
        var w=AchievementAtlas.initial()
        let before=w
        XCTAssertThrowsError(try w.placeCheckpoint(title:"水面",at:AtlasPoint(x:99999,y:99999)))
        XCTAssertEqual(w,before)
        let p=w.activeDomain.center
        try w.placeCheckpoint(title:"第一座",at:p)
        let placed=w
        XCTAssertThrowsError(try w.placeCheckpoint(title:"重叠",at:p))
        XCTAssertEqual(w,placed)
    }
}
