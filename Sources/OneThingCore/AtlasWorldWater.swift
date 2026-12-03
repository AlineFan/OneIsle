import SwiftUI

/// Coastlines and near-shore wave isolines are cached; wave rings come from a Euclidean distance field.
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
        context.fill(Path(bounds),with:.linearGradient(Gradient(colors:[palette.water,palette.waterDeep]),startPoint:CGPoint(x:bounds.midX,y:bounds.minY),endPoint:CGPoint(x:bounds.midX,y:bounds.maxY)))
        var sea=context;sea.clip(to:land,options:.inverse)
        sea.drawLayer {wash in
            wash.addFilter(.blur(radius:10))
            for (width,color,opacity):(Double,Color,Double) in [(64,palette.waterLight,0.4),(26,Theme.color(hex:palette.night ? 0x40607A:0xC3CAB0),0.5),(10,Theme.color(hex:palette.night ? 0x4E6E84:0xD6DAC0),0.6)] {
                wash.stroke(land,with:.color(color.opacity(opacity)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
        }
        // A narrow dark waterline presses the ink edge of every coast into the sea,
        // with a heavier brown-black shadow shifted south-east of each shore.
        sea.drawLayer {shadow in
            shadow.addFilter(.blur(radius:2.4))
            shadow.translateBy(x:1.3,y:1.5)
            shadow.stroke(land,with:.color(Theme.color(hex:palette.night ? 0x0C1C26:0x26221A).opacity(0.42)),style:StrokeStyle(lineWidth:4.2,lineCap:.round,lineJoin:.round))
        }
        sea.drawLayer {edge in
            edge.addFilter(.blur(radius:1.2))
            edge.stroke(land,with:.color(palette.shoreDark.opacity(0.55)),style:StrokeStyle(lineWidth:3.2,lineCap:.round,lineJoin:.round))
        }
    }
    /// Pen wave rings hug each shore, densest near the coast and fading outward.
    static let sceneryWavePaths:[Path]=AtlasGeography.shared.sceneryContours.map(segmentsToPath)
    private static var domainWaveKey:[[[AtlasPoint]]]=[]
    private static var cachedDomainWaves:[Path]=[]
    static func domainWavePaths(domains:[MapDomain])->[Path] {
        let key=domains.map(\.landPolygons)
        if key==domainWaveKey {return cachedDomainWaves}
        let polygons=domains.flatMap{$0.landPolygons.map{$0.map(\.cgPoint)}}
        var frame=CGRect.null
        for polygon in polygons {for p in polygon {frame=frame.union(CGRect(x:p.x,y:p.y,width:0,height:0))}}
        let pad=70.0,origin=CGPoint(x:frame.minX-pad,y:frame.minY-pad)
        let cell=max(2.0,max(frame.width+pad*2,frame.height+pad*2)/1000)
        let columns=Int((frame.width+pad*2)/cell)+1,rows=Int((frame.height+pad*2)/cell)+1
        let mask=AtlasGeography.rasterize(polygons,origin:origin,cell:cell,columns:columns,rows:rows)
        let field=AtlasGeography.distanceField(mask:mask,columns:columns,rows:rows,cell:cell,ripple:true)
        cachedDomainWaves=AtlasGeography.isolines(field:field,origin:origin,cell:cell,columns:columns,rows:rows,maxLevel:52).map(segmentsToPath)
        domainWaveKey=key
        return cachedDomainWaves
    }
    static func waveAlpha(_ ring:Int)->Double {max(0.16,0.5-Double(ring)*0.02)}
    private static func segmentsToPath(_ segments:[CGPoint])->Path {
        var p=Path()
        for i in stride(from:0,to:segments.count-1,by:2) {p.move(to:segments[i]);p.addLine(to:segments[i+1])}
        return p
    }
}
