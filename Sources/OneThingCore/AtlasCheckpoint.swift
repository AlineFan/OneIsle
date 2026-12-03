import Foundation

struct AtlasCheckpoint:Identifiable,Codable,Equatable {
    let id:UUID
    let domainID:UUID
    var title:String
    var position:AtlasPoint
    var completed:Bool=false
}
extension AchievementAtlas {
    var checkpoints:[AtlasCheckpoint] {get{milestoneMarkers ?? []}set{milestoneMarkers=newValue}}
    @discardableResult mutating func placeCheckpoint(title:String,at point:AtlasPoint) throws -> UUID {
        guard let domain=domains.first(where:{AtlasDomainGeometry.contains(point,in:$0)}) else{throw AtlasActionError.water}
        try saveCheckpoint(id:nil,title:title,at:point,domainID:domain.id)
        activeDomainID=domain.id
        return checkpoints[checkpoints.count-1].id
    }
    mutating func saveCheckpoint(id:UUID?,title:String,at point:AtlasPoint,domainID:UUID) throws {
        let title=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty,let domain=domains.first(where:{$0.id==domainID}) else{throw FocusError.invalidGoal}
        if let id {
            guard let i=checkpoints.firstIndex(where:{$0.id==id}) else{throw FocusError.invalidGoal}
            checkpoints[i].title=title
        } else {
            guard AtlasDomainGeometry.contains(point,in:domain) else{throw AtlasActionError.water}
            if let issue=achievementPlacementIssue(at:point,kind:.academyHall){throw issue}
            checkpoints.append(AtlasCheckpoint(id:UUID(),domainID:domainID,title:title,position:point))
        }
    }
}
