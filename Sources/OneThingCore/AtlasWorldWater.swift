import SwiftUI

/// Only the coastline is cached. No distance-field contours are generated or drawn.
enum AtlasWorldWater {
    private static var cachedLand:[[[AtlasPoint]]]=[]
    private static var cachedPath=Path()
    static func path(domains:[MapDomain])->Path {
        let land=domains.map(\.landPolygons)
        if land==cachedLand {return cachedPath}
        let scenery=AtlasGeography.shared.shores.dropFirst(3).map{$0.map{CGPoint(x:($0.x-480)*1.3,y:($0.y-300)*1.3)}}
        cachedPath=Path()
        for polygon in scenery+domains.flatMap({$0.landPolygons.map{$0.map(\.cgPoint)}}) {cachedPath.addPath(coast(polygon))}
        cachedLand=land;return cachedPath
    }
    static func coast(_ points:[CGPoint])->Path {
        guard points.count>2 else{return Path()}
        var p=Path();let last=points.last!,first=points[0]
        p.move(to:CGPoint(x:(last.x+first.x)/2,y:(last.y+first.y)/2))
        for i in points.indices {let a=points[i],b=points[(i+1)%points.count];p.addQuadCurve(to:CGPoint(x:(a.x+b.x)/2,y:(a.y+b.y)/2),control:a)}
        p.closeSubpath();return p
    }
    static func draw(context:inout GraphicsContext,land:Path,bounds:CGRect,palette:AtlasPalette){
        let deep=Theme.color(hex:palette.night ? 0x112233:0x558EAE),mid=Theme.color(hex:palette.night ? 0x1B3246:0x67A2BE)
        context.fill(Path(bounds),with:.linearGradient(Gradient(colors:[mid,deep]),startPoint:CGPoint(x:bounds.minX,y:bounds.minY),endPoint:CGPoint(x:bounds.maxX,y:bounds.maxY)))
        var sea=context;sea.clip(to:land,options:.inverse)
        sea.drawLayer {wash in
            wash.addFilter(.blur(radius:16))
            for (width,color,opacity):(Double,UInt32,Double) in [(170,0x7EBBC8,0.35),(85,0x7EBBC8,0.48),(32,0x96CDD0,0.8)] {
                wash.stroke(land,with:.color(Theme.color(hex:palette.night ? 0x365A70:color).opacity(opacity)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
        }
    }
}
