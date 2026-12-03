import Foundation

enum AtlasActionError:LocalizedError {
    case lastDomain,missingAchievement,alreadyPlaced,emptyRecord,water,occupied,emptyDomainName,missingDomain,noExpansionSpace
    var errorDescription:String? {
        switch self {
        case .noExpansionSpace:return "当前海岸周围空间不足，请切换领域后再扩展。"
        case .emptyDomainName:return "领域名称不能为空。"
        case .missingDomain:return "这个领域已不存在。"
        case .lastDomain:return "至少保留一个领域；可先新建领域再删除当前领域。"
        case .missingAchievement:return "这条待放置成绩已不存在。"
        case .alreadyPlaced:return "这条成绩已经放置，每条成绩只能放置一个物件。"
        case .emptyRecord:return "请写下简短的成绩描述。"
        case .water:return "请在陆地上选择位置。"
        case .occupied:return "这里已有物件，请换一处空地。"
        }
    }
}
extension AchievementAtlas {
    var pendingAchievements:[MapAchievement] {achievements.filter{!$0.isPlaced}}
    var visibleOriginalShores:Set<Int> {
        Set(AtlasGeography.shared.shores.indices.filter{$0>2}).union(domains.compactMap(\.referenceShore))
    }
    mutating func renameDomain(_ id:UUID,to name:String) throws {
        let name=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty else{throw AtlasActionError.emptyDomainName}
        guard let index=domains.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingDomain}
        domains[index].name=name
    }
    mutating func deleteDomain(_ id:UUID) throws {
        guard domains.contains(where:{$0.id==id}) else{return}
        guard domains.count>1 else{throw AtlasActionError.lastDomain}
        domains.removeAll{$0.id==id};links.removeAll{$0.from==id || $0.to==id}
        checkpoints.removeAll{$0.domainID==id};milestones.removeAll{$0.domainID==id};achievements.removeAll{$0.domainID==id}
        cityPieces.removeAll{$0.domainID==id}
        if activeDomainID==id {activeDomainID=domains[0].id}
    }
    mutating func deleteAchievement(_ id:UUID) throws {
        guard let index=achievements.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingAchievement}
        achievements.remove(at:index)
    }
    @discardableResult mutating func recordAchievement(_ description:String,now:Date=Date()) throws -> UUID {
        let note=description.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !note.isEmpty else{throw AtlasActionError.emptyRecord}
        let id=UUID(),d=activeDomain
        achievements.append(MapAchievement(id:id,domainID:d.id,title:String(note.prefix(40)),kind:.pineTree,roofColor:d.accent,position:d.center,seed:SeededRNG.seed(id),minutes:0,completedAt:now,note:note,obsidianPath:nil,recordID:nil,placed:false))
        return id
    }
    func achievementPlacementIssue(at point:AtlasPoint,kind:AchievementKind,excluding id:UUID?=nil)->AtlasActionError? {
        let radius=kind == .grass ? 44.0:([.academyHall,.barn,.lighthouse].contains(kind) ? 36.0:16.0)
        guard let d=domains.first(where:{AtlasDomainGeometry.contains(point,in:$0)}),
              [(-radius,0.0),(radius,0),(0,-radius),(0,radius)].allSatisfy({AtlasDomainGeometry.contains(AtlasPoint(x:point.x+$0.0,y:point.y+$0.1),in:d)}) else{return .water}
        if kind == .grass {return nil}
        if checkpoints.contains(where:{$0.position.distance(to:point)<radius+25}) {return .occupied}
        if achievements.contains(where:{$0.id != id && $0.isPlaced && $0.kind != .grass && $0.position.distance(to:point)<radius+12}) || milestones.contains(where:{$0.position.distance(to:point)<radius+24}) || cityPieces.contains(where:{$0.position.distance(to:point)<radius+10}) {return .occupied}
        return nil
    }
    mutating func placeAchievement(_ id:UUID,description:String,kind:AchievementKind,roof:UInt32,rotation:Int,at point:AtlasPoint) throws {
        guard let i=achievements.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingAchievement}
        guard !achievements[i].isPlaced else{throw AtlasActionError.alreadyPlaced}
        let note=description.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !note.isEmpty else{throw AtlasActionError.emptyRecord}
        if let issue=achievementPlacementIssue(at:point,kind:kind,excluding:id) {throw issue}
        let domain=domain(at:point)
        achievements[i].note=note;achievements[i].kind=kind;achievements[i].roofColor=roof
        achievements[i].rotation=rotation%4;achievements[i].position=point
        achievements[i].domainID=domain.id;achievements[i].placed=true;activeDomainID=domain.id
    }
    func description(for entity:AtlasEntity)->(title:String,text:String)? {
        switch entity.kind {
        case .achievement:
            guard let a=achievements.first(where:{$0.id==entity.id}) else{return nil}
            return (a.title,a.note.isEmpty ? a.title:a.note)
        case .milestone:
            guard let m=milestones.first(where:{$0.id==entity.id}) else{return nil}
            return (m.title,"目标 · \(m.completedSteps)/\(m.targetSteps) 步"+(m.progress==1 ? " · 已达成":""))
        case .checkpoint:
            guard let m=checkpoints.first(where:{$0.id==entity.id}) else{return nil}
            return (m.title,m.completed ? "里程碑 · 已完成":"里程碑 · 未完成")
        case .city:
            guard let p=cityPieces.first(where:{$0.id==entity.id}) else{return nil}
            return (p.kind.title,"旧版地图物件 · 未关联成绩记录")
        }
    }
}
