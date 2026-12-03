import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore
final class AtlasRenderingRebuildTests:XCTestCase {
    func testTreeCanopyMustFitWholeLandIncludingNarrowInlets() {
        let solid=Path(CGRect(x:-100,y:-100,width:200,height:200))
        XCTAssertTrue(ReferenceTreeArt.fits(at:.zero,in:solid))
        let inlet=Path(solid.cgPath.subtracting(CGPath(rect:CGRect(x:-100,y:-25,width:120,height:5),transform:nil)))
        XCTAssertFalse(ReferenceTreeArt.fits(at:.zero,in:inlet))
    }
    func testCoastUsesQuadraticCurvesInsteadOfDistanceContours() {
        let p=AtlasWorldWater.coast([CGPoint(x:0,y:0),CGPoint(x:100,y:0),CGPoint(x:100,y:100),CGPoint(x:0,y:100)])
        var curves=0,lines=0
        p.forEach{e in switch e {case .quadCurve:curves+=1;case .line:lines+=1;default:break}}
        XCTAssertEqual(curves,4);XCTAssertEqual(lines,0)
    }
    @MainActor func testWaterShallowsAreLighterAndNightIsDarker() throws {
        func render(_ night:Bool) throws -> NSBitmapImageRep {
            let content=Canvas{c,size in AtlasWorldWater.draw(context:&c,land:Path(ellipseIn:CGRect(x:110,y:110,width:80,height:80)),bounds:CGRect(origin:.zero,size:size),palette:AtlasPalette(night:night))}.frame(width:300,height:300)
            return NSBitmapImageRep(cgImage:try XCTUnwrap(ImageRenderer(content:content).cgImage))
        }
        let day=try render(false),night=try render(true)
        let shore=try XCTUnwrap(day.colorAt(x:195,y:150)?.usingColorSpace(.deviceRGB)),deep=try XCTUnwrap(day.colorAt(x:295,y:150)?.usingColorSpace(.deviceRGB)),dark=try XCTUnwrap(night.colorAt(x:295,y:150)?.usingColorSpace(.deviceRGB))
        XCTAssertGreaterThan(shore.greenComponent,deep.greenComponent)
        // Gray-green atlas sea: the deep water stays in the green family, not blue.
        XCTAssertGreaterThan(deep.greenComponent,deep.redComponent)
        XCTAssertLessThan(dark.blueComponent,deep.blueComponent)
    }
    @MainActor func testFestivalAutomaticOverrideAndPersistence() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("festival-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false),d=store.achievementAtlas.activeDomain
        XCTAssertFalse(store.achievementAtlas.festiveEnabled)
        try store.updateAchievementAtlas{try $0.saveCheckpoint(id:nil,title:"庆祝",at:d.center,domainID:d.id);$0.checkpoints[0].completed=true}
        XCTAssertTrue(store.achievementAtlas.festiveEnabled)
        try store.updateAchievementAtlas{$0.festiveOverride=false}
        let loaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertFalse(loaded.achievementAtlas.festiveEnabled)
        try loaded.updateAchievementAtlas{$0.festiveOverride=nil}
        XCTAssertTrue(loaded.achievementAtlas.festiveEnabled)
    }
    func testNewBuildingsUseCreditsAndLighthouseHitReachesLantern() throws {
        for kind:AchievementKind in [.barn,.lighthouse] {
            var w=AchievementAtlas.initial();let p=w.activeDomain.center,id=try w.recordAchievement("建筑成绩")
            try w.placeAchievement(id,description:"建筑",kind:kind,roof:AchievementAtlas.roofs[0],rotation:0,at:p)
            XCTAssertThrowsError(try w.placeAchievement(id,description:"重复",kind:kind,roof:0,rotation:0,at:p))
            if kind == .lighthouse {XCTAssertEqual(w.hit(AtlasPoint(x:p.x,y:p.y-80),zoom:2.5),AtlasEntity(kind:.achievement,id:id))}
            XCTAssertEqual(try JSONDecoder().decode(AchievementAtlas.self,from:JSONEncoder().encode(w)),w)
            try w.deleteAchievement(id);XCTAssertTrue(w.achievements.isEmpty)
        }
    }
    func testBeaconRotatesAndRoofPaletteMatchesSpecification() {
        XCTAssertNotEqual(AtlasFestiveLayer.beam(at:.zero,time:0),AtlasFestiveLayer.beam(at:.zero,time:10))
        XCTAssertEqual(AchievementAtlas.roofs,[0x47788D,0xC79940,0xC5522F,0x7EAA61,0x8E9599])
    }
}
