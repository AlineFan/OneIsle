import XCTest
import CoreGraphics
@testable import OneThingCore

final class AtlasExpansionTests:XCTestCase {
    func testExpansionPreservesOldLandObjectsAndDomainIdentity() throws {
        for index in 0..<3 {
            var world=AchievementAtlas.initial(),d=world.domains[index]
            world.activeDomainID=d.id
            world.addMilestone(title:"保留目标",steps:20,kind:.pineTree,at:d.center,domain:d)
            world.plant(title:"保留建筑",note:"成绩",kind:.cottage,at:d.center,domain:d)
            let goals=world.milestones,achievements=world.achievements,origin=world.journeyOrigin
            for _ in 0..<3 {
                let before=AtlasDomainGeometry.landPath(d.landPolygons)
                let area=d.landPolygons.reduce(0.0){$0+AtlasDomainGeometry.area($1)}
                try world.expandDomain(d.id)
                let expanded=world.domains[index],after=AtlasDomainGeometry.landPath(expanded.landPolygons)
                XCTAssertEqual(expanded.id,d.id);XCTAssertEqual(expanded.name,d.name)
                XCTAssertEqual(expanded.center,d.center);XCTAssertEqual(world.domains.count,3)
                XCTAssertLessThanOrEqual(expanded.landPolygons.count,d.landPolygons.count)
                XCTAssertGreaterThan(expanded.landPolygons.reduce(0.0){$0+AtlasDomainGeometry.area($1)},area+10000)
                // Sample the old interior, excluding floating-point boundary points.
                for y in stride(from:d.bounds.minY,to:d.bounds.maxY,by:15) {
                    for x in stride(from:d.bounds.minX,to:d.bounds.maxX,by:15) where before.contains(CGPoint(x:x,y:y)) {
                        XCTAssertTrue(after.contains(CGPoint(x:x,y:y)))
                    }
                }
                for other in world.domains where other.id != d.id {
                    let neighbor=AtlasDomainGeometry.landPath(other.landPolygons)
                    XCTAssertLessThanOrEqual(pathArea(after.intersection(neighbor)),pathArea(before.intersection(neighbor))+1)
                }
                XCTAssertEqual(world.milestones,goals);XCTAssertEqual(world.achievements,achievements)
                XCTAssertEqual(world.journeyOrigin,origin)
                let added=after.subtracting(before)
                let newPoint=(0..<200).map{i in AtlasPoint(x:added.boundingBoxOfPath.minX+Double(i%20)*added.boundingBoxOfPath.width/20,y:added.boundingBoxOfPath.minY+Double(i/20)*added.boundingBoxOfPath.height/10)}.first{added.contains($0.cgPoint) && world.achievementPlacementIssue(at:$0,kind:.pineTree)==nil}
                XCTAssertNotNil(newPoint,"Expanded land must have usable space for targets")
                d=expanded
            }
        }
    }
    private func pathArea(_ path:CGPath)->Double {
        var area=0.0,points:[AtlasPoint]=[]
        path.applyWithBlock { element in
            switch element.pointee.type {
            case .moveToPoint:points=[AtlasPoint(x:element.pointee.points[0].x,y:element.pointee.points[0].y)]
            case .addLineToPoint:points.append(AtlasPoint(x:element.pointee.points[0].x,y:element.pointee.points[0].y))
            case .closeSubpath:area+=AtlasDomainGeometry.area(points);points=[]
            default:break
            }
        }
        return area
    }
    @MainActor func testExpansionPersistsAndFailureDoesNotChangeStore() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("expand-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let disk=try PersistenceManager(fileURL:url),store=try FocusStore(persistence:disk,automaticallyTick:false)
        let id=store.achievementAtlas.activeDomainID
        try store.updateAchievementAtlas{try $0.expandDomain(id)}
        let loaded=try FocusStore(persistence:disk,automaticallyTick:false)
        XCTAssertEqual(loaded.achievementAtlas,store.achievementAtlas)
        let failing=ExpansionPersistence(),other=try FocusStore(persistence:failing,automaticallyTick:false)
        let before=other.achievementAtlas;failing.fail=true
        XCTAssertThrowsError(try other.updateAchievementAtlas{try $0.expandDomain(before.activeDomainID)})
        XCTAssertEqual(other.achievementAtlas,before)
        XCTAssertThrowsError(try other.updateAchievementAtlas{try $0.expandDomain(UUID())})
    }
    func testWaterCacheChangesWhenSameDomainExpands() throws {
        var world=AchievementAtlas.initial()
        let before=AtlasWorldWater.path(domains:world.domains)
        try world.expandDomain(world.activeDomainID)
        let after=AtlasWorldWater.path(domains:world.domains)
        XCTAssertNotEqual(before,after)
        XCTAssertEqual(after,AtlasWorldWater.path(domains:world.domains))
    }
    func testGeneratedArchipelagoExpandsWithoutAddingIslandsAndAcceptsNewGoal() throws {
        var world=AchievementAtlas.initial()
        let old=world.expand(name:"写作",accent:0x7FA372)
        try world.expandDomain(old.id)
        let grown=world.activeDomain
        XCTAssertEqual(grown.id,old.id)
        XCTAssertLessThanOrEqual(grown.landPolygons.count,old.landPolygons.count)
        let added=AtlasDomainGeometry.landPath(grown.landPolygons).subtracting(AtlasDomainGeometry.landPath(old.landPolygons))
        let bounds=added.boundingBoxOfPath
        let points=(0..<400).map{i in AtlasPoint(x:bounds.minX+Double(i%20)*bounds.width/20,y:bounds.minY+Double(i/20)*bounds.height/20)}
        let point=try XCTUnwrap(points.first{added.contains($0.cgPoint) && world.achievementPlacementIssue(at:$0,kind:.pineTree)==nil})
        let id=world.addMilestone(title:"新增目标",steps:10,kind:.pineTree,at:point,domain:grown)
        XCTAssertEqual(world.milestones.last?.id,id)
        XCTAssertEqual(world.milestones.last?.position,point)
        XCTAssertEqual(world.milestones.last?.route.samples.first,world.journeyOrigin)
    }
    func testFullyBlockedCoastReturnsErrorWithoutChangingLand() throws {
        let d=AtlasDomainGeometry.make(name:"被围住",accent:0,center:AtlasPoint(x:0,y:0),rx:100,ry:80,seed:1)
        let wall=[AtlasPoint(x:-1000,y:-1000),AtlasPoint(x:1000,y:-1000),AtlasPoint(x:1000,y:1000),AtlasPoint(x:-1000,y:1000)]
        XCTAssertThrowsError(try AtlasDomainGeometry.expanded(d,avoiding:[wall]))
    }
}
private final class ExpansionPersistence:PersistenceProtocol {
    var data=StoredData(),fail=false
    func load() throws -> StoredData {data}
    func save(_ data:StoredData) throws {if fail {throw CocoaError(.fileWriteNoPermission)};self.data=data}
}
