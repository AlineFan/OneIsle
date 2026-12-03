import Foundation
import CoreGraphics

extension AtlasDomainGeometry {
    static func landPath(_ polygons:[[AtlasPoint]])->CGPath {
        let path=CGMutablePath()
        for polygon in polygons where !polygon.isEmpty {
            path.move(to:polygon[0].cgPoint)
            for point in polygon.dropFirst() {path.addLine(to:point.cgPoint)}
            path.closeSubpath()
        }
        return path.normalized(using:.evenOdd)
    }
    static func area(_ polygon:[AtlasPoint])->Double {
        abs(polygon.indices.reduce(0.0){sum,i in
            let a=polygon[i],b=polygon[(i+1)%polygon.count]
            return sum+a.x*b.y-b.x*a.y
        })/2
    }
    static func expanded(_ domain:MapDomain,avoiding obstacles:[[AtlasPoint]]) throws -> MapDomain {
        let old=landPath(domain.landPolygons),blocked=landPath(obstacles)
        let clearance=blocked.union(blocked.copy(strokingWithWidth:44,lineCap:.round,lineJoin:.round,miterLimit:2))
        // Attach a peninsula to the outer coast. A geometric union preserves every old land point.
        let phase=Double(domain.seed%1000)/1000*Double.pi*2
        for step in 0..<40 {
            let angle=phase+Double(step)*2.399963229728653,dx=cos(angle),dy=sin(angle)
            let anchor=domain.outline.max{($0.x*dx+$0.y*dy)<($1.x*dx+$1.y*dy)}!
            let length=170.0+Double(step%3)*20,width=86.0+Double(step%4)*9
            let peninsula=(0..<128).map { i -> AtlasPoint in
                let a=Double(i)/128*Double.pi*2
                let r=1+0.09*sin(a*3+phase)+0.045*cos(a*7+phase)
                let x=82+cos(a)*length*r,y=sin(a)*width*r
                return AtlasPoint(x:anchor.x+x*dx-y*dy,y:anchor.y+x*dy+y*dx)
            }
            let available=landPath([peninsula]).subtracting(clearance).flattened(threshold:0.5)
            let connected=available.componentsSeparated().filter{!$0.intersection(old).isEmpty}
            guard !connected.isEmpty else{continue}
            let merged=connected.reduce(old){$0.union($1)}.flattened(threshold:0.5)
            var polygons:[[AtlasPoint]]=[],points:[AtlasPoint]=[]
            merged.applyWithBlock { element in
                switch element.pointee.type {
                case .moveToPoint:if points.count>=3 {polygons.append(points)};points=[AtlasPoint(x:element.pointee.points[0].x,y:element.pointee.points[0].y)]
                case .addLineToPoint:points.append(AtlasPoint(x:element.pointee.points[0].x,y:element.pointee.points[0].y))
                case .closeSubpath:if points.count>=3 {polygons.append(points)};points=[]
                default:break
                }
            }
            if points.count>=3 {polygons.append(points)}
            // Discard subpixel slivers already present in the traced reference coast.
            polygons.removeAll{area($0)<1}
            // Reject detached land and enclosed holes; expansion must stay connected to this coast.
            guard !polygons.isEmpty,polygons.count<=domain.landPolygons.count,
                  polygons.reduce(0.0,{$0+area($1)})>domain.landPolygons.reduce(0.0,{$0+area($1)})+10000 else{continue}
            polygons.sort{area($0)>area($1)}
            var result=domain
            result.outline=polygons[0];result.islands=polygons.count>1 ? Array(polygons.dropFirst()):nil
            result.expanded=true
            let all=polygons.flatMap{$0}
            result.radiusX=all.map{abs($0.x-domain.center.x)}.max()!
            result.radiusY=all.map{abs($0.y-domain.center.y)}.max()!
            return result
        }
        throw AtlasActionError.noExpansionSpace
    }
}

extension AchievementAtlas {
    mutating func expandDomain(_ id:UUID) throws {
        guard let index=domains.firstIndex(where:{$0.id==id}) else{throw AtlasActionError.missingDomain}
        let scenery=AtlasGeography.shared.shores.dropFirst(3).map{$0.map{AtlasPoint(x:($0.x-480)*1.3,y:($0.y-300)*1.3)}}
        let departure=(0..<32).map { i in
            let angle=Double(i)/32*Double.pi*2
            return AtlasPoint(x:journeyOrigin.x+cos(angle)*30,y:journeyOrigin.y+sin(angle)*30)
        }
        let obstacles=domains.filter{$0.id != id}.flatMap(\.landPolygons)+scenery+[departure]
        domains[index]=try AtlasDomainGeometry.expanded(domains[index],avoiding:obstacles)
    }
    /// One-off layout migration (layoutVersion 1): pull spread-out domains into a compact
    /// cluster so the whole map fits on screen. Springs relax domain centers to a narrow
    /// water gap; every object belonging to a domain translates by the same delta, so
    /// shapes, routes and relative placement are preserved. Scenery continents stay put.
    mutating func compactDomains() {
        layoutVersion=2
        guard domains.count>1 else{return}
        let scenery=AtlasGeography.shared.shores.dropFirst(3).map { polygon -> (AtlasPoint,Double) in
            let points=polygon.map{AtlasPoint(x:($0.x-480)*1.3,y:($0.y-300)*1.3)}
            let c=AtlasPoint(x:points.map(\.x).reduce(0,+)/Double(points.count),y:points.map(\.y).reduce(0,+)/Double(points.count))
            return (c,points.map{$0.distance(to:c)}.max()!)
        }
        var centers=domains.map(\.center)
        let radii=domains.map{max($0.radiusX,$0.radiusY)}
        let obstacles=scenery+[(journeyOrigin,60.0)]
        // Coastline offsets from each domain's own center: translation-invariant, so the
        // gap target stays stable while centers move (projecting live centers instead
        // feeds the drift back into the target and the relaxation explodes).
        let offsets=domains.map{d in d.landPolygons.flatMap{$0}.map{AtlasPoint(x:$0.x-d.center.x,y:$0.y-d.center.y)}}
        // Gap between two domains is measured along the axis between them, by projecting
        // the real coastlines onto it: long thin islands pack closely side by side,
        // while still never overlapping head-on. Coast-to-coast clearance is 36pt.
        func gap(_ i:Int,_ j:Int)->Double {
            var ux=centers[j].x-centers[i].x,uy=centers[j].y-centers[i].y
            let d=max(1e-6,sqrt(ux*ux+uy*uy))
            ux/=d;uy/=d
            let e1=offsets[i].map{$0.x*ux+$0.y*uy}.max() ?? radii[i]
            let e2=offsets[j].map{-($0.x*ux)-$0.y*uy}.max() ?? radii[j]
            return e1+e2+36
        }
        // Alternate spring relaxation with exact gap enforcement until a full round
        // stops moving: springs alone approach the target asymptotically, hard passes
        // alone leave residual tension, so the loop converges on the balance point.
        for _ in 0..<8 {
            let before=centers
            for _ in 0..<120 {
                var shifts=[AtlasPoint](repeating:AtlasPoint(x:0,y:0),count:centers.count)
                for i in centers.indices {
                    for j in centers.indices where j>i {
                        let dx=centers[j].x-centers[i].x,dy=centers[j].y-centers[i].y
                        let d=max(1e-6,sqrt(dx*dx+dy*dy)),need=gap(i,j)
                        let spring=(d-need)*0.08
                        shifts[i].x+=dx/d*spring;shifts[i].y+=dy/d*spring
                        shifts[j].x-=dx/d*spring;shifts[j].y-=dy/d*spring
                    }
                    for (c,r) in obstacles {
                        let dx=centers[i].x-c.x,dy=centers[i].y-c.y
                        let d=max(1e-6,sqrt(dx*dx+dy*dy)),need=radii[i]*1.05+r+24
                        if d<need {let push=(need-d)*0.2;shifts[i].x+=dx/d*push;shifts[i].y+=dy/d*push}
                    }
                }
                var peak=0.0
                for i in centers.indices {centers[i].x+=shifts[i].x;centers[i].y+=shifts[i].y;peak=max(peak,abs(shifts[i].x)+abs(shifts[i].y))}
                if peak<0.01 {break}
            }
            for _ in 0..<20 {
                var settled=true
                for i in centers.indices {
                    for j in centers.indices where j>i {
                        let dx=centers[j].x-centers[i].x,dy=centers[j].y-centers[i].y
                        let d=max(1e-6,sqrt(dx*dx+dy*dy)),need=gap(i,j)
                        if d<need {
                            let push=(need-d)/2
                            centers[i].x-=dx/d*push;centers[i].y-=dy/d*push
                            centers[j].x+=dx/d*push;centers[j].y+=dy/d*push
                            settled=false
                        }
                    }
                    for (c,r) in obstacles {
                        let dx=centers[i].x-c.x,dy=centers[i].y-c.y
                        let d=max(1e-6,sqrt(dx*dx+dy*dy)),need=radii[i]*1.05+r+24
                        if d<need {centers[i].x+=dx/d*(need-d);centers[i].y+=dy/d*(need-d);settled=false}
                    }
                }
                if settled {break}
            }
            let moved=zip(before,centers).map{abs($0.1.x-$0.0.x)+abs($0.1.y-$0.0.y)}.max() ?? 0
            if moved<0.5 {break}
        }
        for (i,domain) in domains.enumerated() {
            let dx=centers[i].x-domain.center.x,dy=centers[i].y-domain.center.y
            guard abs(dx)+abs(dy)>0.5 else{continue}
            let oldLand=AtlasDomainGeometry.landPath(domain.landPolygons),id=domain.id
            domains[i].center=centers[i]
            domains[i].outline=domain.outline.map{AtlasPoint(x:$0.x+dx,y:$0.y+dy)}
            if let islands=domain.islands {domains[i].islands=islands.map{$0.map{AtlasPoint(x:$0.x+dx,y:$0.y+dy)}}}
            for a in achievements.indices where achievements[a].domainID==id {
                achievements[a].position.x+=dx;achievements[a].position.y+=dy
            }
            for m in milestones.indices where milestones[m].domainID==id {
                milestones[m].position.x+=dx;milestones[m].position.y+=dy
                milestones[m].route=journeyRoute(to:milestones[m].position)
            }
            if var markers=milestoneMarkers {
                for c in markers.indices where markers[c].domainID==id {markers[c].position.x+=dx;markers[c].position.y+=dy}
                milestoneMarkers=markers
            }
            for l in links.indices {
                let link=links[l]
                let a=link.from==id ? AtlasPoint(x:link.a.x+dx,y:link.a.y+dy):link.a
                let b=link.to==id ? AtlasPoint(x:link.b.x+dx,y:link.b.y+dy):link.b
                links[l]=DomainLink(from:link.from,to:link.to,a:a,b:b)
            }
            // Town pieces keep iso-grid coordinates; only pieces standing on this
            // domain's own land move with it (scenery villages stay on their continents).
            for p in cityPieces.indices where cityPieces[p].domainID==id && oldLand.contains(cityPieces[p].position.cgPoint) {
                cityPieces[p].column+=Int(((dx/AtlasCity.stepX+dy/AtlasCity.stepY)/2).rounded())
                cityPieces[p].row+=Int(((dy/AtlasCity.stepY-dx/AtlasCity.stepX)/2).rounded())
            }
        }
    }
}
