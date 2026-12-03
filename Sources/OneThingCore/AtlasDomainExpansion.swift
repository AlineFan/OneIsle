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
        let obstacles=domains.filter{$0.id != id}.flatMap(\.landPolygons)+scenery
        domains[index]=try AtlasDomainGeometry.expanded(domains[index],avoiding:obstacles)
    }
}
