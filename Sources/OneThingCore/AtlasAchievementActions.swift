import Foundation

enum AtlasActionError:LocalizedError {
    case focusPlantOnly
    case lastDomain,missingAchievement,alreadyPlaced,emptyRecord,water,occupied,emptyDomainName,missingDomain,noExpansionSpace,shoreWater,shoreSpace
    var errorDescription:String? {
        switch self {
        case .focusPlantOnly:return L("专注奖励只能选择普通树木、花或草皮。")
        case .noExpansionSpace:return L("当前海岸周围空间不足，请切换领域后再扩展。")
        case .emptyDomainName:return L("领域名称不能为空。")
        case .missingDomain:return L("这个领域已不存在。")
        case .lastDomain:return L("至少保留一个领域；可先新建领域再删除当前领域。")
        case .missingAchievement:return L("这条待放置成绩已不存在。")
        case .alreadyPlaced:return L("这条成绩已经放置，每条成绩只能放置一个物件。")
        case .emptyRecord:return L("请写下简短的成绩描述。")
        case .shoreSpace:return L("此处靠近岸边，空间不足，请稍向陆地内侧移动。")
        case .shoreWater:return L("请在领域海岸旁的空水面放置码头。")
        case .water:return L("请在陆地上选择位置。")
        case .occupied:return L("这里已有物件，请换一处空地。")
        }
    }
}
extension AchievementAtlas {
    // Older focus rewards used the full catalog. Preserve their provenance and
    // coordinates; only replace non-plant artwork. Repeating this is a no-op.
    @discardableResult mutating func migrateFocusPlants()->Bool {
        var changed=false
        for i in achievements.indices where !achievements[i].allows(achievements[i].kind) {
            achievements[i].kind = .pineTree;changed=true
        }
        return changed
    }
    mutating func editAchievement(_ id:UUID,description:String,kind:AchievementKind,roof:UInt32) throws {
        guard let i=achievements.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingAchievement}
        guard achievements[i].allows(kind) else{throw AtlasActionError.focusPlantOnly}
        let note=description.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !note.isEmpty else{throw AtlasActionError.emptyRecord}
        if achievements[i].isPlaced,let issue=achievementPlacementIssue(at:achievements[i].position,kind:kind,excluding:id){throw issue}
        achievements[i].title=String(note.prefix(40));achievements[i].note=note
        achievements[i].kind=kind;achievements[i].roofColor=roof
    }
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
    // Match the web engine's 48 × 48 terrain grid. A dock occupies a water
    // cell sharing an edge with land; inland and open-ocean points are rejected.
    func dockDomain(at point:AtlasPoint)->MapDomain? {
        guard point.x.isFinite,point.y.isFinite,!domains.contains(where:{AtlasDomainGeometry.contains(point,in:$0)}) else{return nil}
        return domains.first {domain in
            let points=domain.landPolygons.flatMap{$0},xs=points.map(\.x),ys=points.map(\.y)
            let minX=xs.min()!,maxX=xs.max()!,minY=ys.min()!,maxY=ys.max()!
            let unit=max(1,(maxX-minX)/38,(maxY-minY)/38),cx=(minX+maxX)/2,cy=(minY+maxY)/2
            let x=floor((point.x-cx)/unit+24),y=floor((point.y-cy)/unit+24)
            guard (1...46).contains(x),(1...46).contains(y) else{return false}
            let center=AtlasPoint(x:(x+0.5-24)*unit+cx,y:(y+0.5-24)*unit+cy)
            guard !domains.contains(where:{AtlasDomainGeometry.contains(center,in:$0)}) else{return false}
            return [(unit,0.0),(-unit,0),(0,unit),(0,-unit)].contains{dx,dy in AtlasDomainGeometry.contains(AtlasPoint(x:center.x+dx,y:center.y+dy),in:domain)}
        }
    }
    func achievementPlacementIssue(at point:AtlasPoint,kind:AchievementKind,excluding id:UUID?=nil)->AtlasActionError? {
        let radius=kind == .grass ? 44.0:([.academyHall,.barn,.mill,.celebrationFlags,.festivalLights].contains(kind) ? 36.0:16.0)
        if kind == .dock {
            let savedDock=achievements.contains{$0.id==id && $0.isPlaced && $0.kind == .dock && $0.position.distance(to:point)<0.001}
            guard savedDock || dockDomain(at:point) != nil else{return .shoreWater}
        } else {
            guard let d=domains.first(where:{AtlasDomainGeometry.contains(point,in:$0)}) else{return .water}
            guard [(-radius,0.0),(radius,0),(0,-radius),(0,radius)].allSatisfy({AtlasDomainGeometry.contains(AtlasPoint(x:point.x+$0.0,y:point.y+$0.1),in:d)}) else{return .shoreSpace}
        }
        if kind == .grass {return nil}
        if checkpoints.contains(where:{$0.position.distance(to:point)<radius+25}) {return .occupied}
        if achievements.contains(where:{$0.id != id && $0.isPlaced && $0.kind != .grass && $0.position.distance(to:point)<radius+12}) || milestones.contains(where:{$0.position.distance(to:point)<radius+24}) || cityPieces.contains(where:{$0.position.distance(to:point)<radius+10}) {return .occupied}
        return nil
    }
    mutating func placeAchievement(_ id:UUID,description:String,kind:AchievementKind,roof:UInt32,rotation:Int,at point:AtlasPoint) throws {
        guard let i=achievements.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingAchievement}
        guard !achievements[i].isPlaced else{throw AtlasActionError.alreadyPlaced}
        guard achievements[i].allows(kind) else{throw AtlasActionError.focusPlantOnly}
        let note=description.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !note.isEmpty else{throw AtlasActionError.emptyRecord}
        if let issue=achievementPlacementIssue(at:point,kind:kind,excluding:id) {throw issue}
        let domain=kind == .dock ? dockDomain(at:point)!:domain(at:point)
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
            return (m.title,L("目标 · {0}/{1} 步", m.completedSteps, m.targetSteps)+(m.progress==1 ? L(" · 已达成"):""))
        case .checkpoint:
            guard let m=checkpoints.first(where:{$0.id==entity.id}) else{return nil}
            return (m.title,m.completed ? L("里程碑 · 已完成"):L("里程碑 · 未完成"))
        case .city:
            guard let p=cityPieces.first(where:{$0.id==entity.id}) else{return nil}
            return (p.kind.title,L("旧版地图物件 · 未关联成绩记录"))
        }
    }
}
