import SwiftUI

/// Hills are small clusters of short nested pen arcs; there are no mountain silhouettes.
enum AtlasRelief {
    static func ridge(at origin:CGPoint,width:Double,height:Double,seed:UInt64,highland:Bool=false,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:origin.x,y:origin.y)
        var rng=SeededRNG(seed:seed)
        let rings=highland ? 6:4
        for ring in 0..<rings {
            let t=(Double(ring)+1)/(Double(rings)+0.5)
            let rx=width*0.5*t*(0.92+rng.unit()*0.16),ry=height*t*(0.9+rng.unit()*0.2)
            let segments=max(3,Int(rx*2.2/9))
            for s in 0..<segments {
                guard rng.unit()>0.22 else{continue}
                let a0=Double.pi*(1.06+0.88*Double(s)/Double(segments))
                let a1=a0+Double.pi*0.88/Double(segments)*0.7
                let jx=(rng.unit()-0.5)*2.2,jy=(rng.unit()-0.5)*1.6
                var arc=Path()
                arc.move(to:CGPoint(x:cos(a0)*rx+jx,y:sin(a0)*ry+jy))
                let mid=(a0+a1)/2
                arc.addQuadCurve(to:CGPoint(x:cos(a1)*rx+jx,y:sin(a1)*ry+jy),control:CGPoint(x:cos(mid)*rx*1.08+jx,y:sin(mid)*ry*1.08+jy))
                c.stroke(arc,with:.color(palette.ink.opacity(0.55-0.1*abs(t-0.4))),style:StrokeStyle(lineWidth:0.6,lineCap:.round))
            }
        }
    }
    static func road(_ path:Path,context:inout GraphicsContext,palette:AtlasPalette,width:Double=4.5){
        context.drawLayer {soft in
            soft.addFilter(.blur(radius:2.1))
            soft.stroke(path,with:.color(palette.road.opacity(0.22)),style:StrokeStyle(lineWidth:width+5,lineCap:.round,lineJoin:.round))
        }
        for i in 0..<24 {
            let t=Double(i)/24,w=width*(0.9+0.16*sin(t*19)+0.08*cos(t*37))
            context.stroke(path.trimmedPath(from:t,to:min(1,t+1/24+0.003)),with:.color(palette.road.opacity(0.6)),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
        }
        context.stroke(path,with:.color(Theme.color(hex:palette.night ? 0x857B62:0xEAE0BE).opacity(0.3)),style:StrokeStyle(lineWidth:width*0.42,lineCap:.round,lineJoin:.round))
    }
    static func landscape(polygons:[[CGPoint]],seed:UInt64,desert:Bool,context:inout GraphicsContext,palette:AtlasPalette){
        var path=Path();polygons.forEach{path.addPath(AtlasWorldWater.coast($0))}
        guard !path.isEmpty else{return}
        let bounds=path.boundingRect
        let colors:[Color]=desert ? [Theme.color(hex:palette.night ? 0x65533E:0xD0C488),Theme.color(hex:palette.night ? 0x534637:0xC8C181)]:[palette.grassLight,palette.grass,palette.grassShade]
        context.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:bounds.minX,y:bounds.minY),endPoint:CGPoint(x:bounds.maxX,y:bounds.maxY)))
        // Watercolor deposit: the land darkens slightly right at its ink edge.
        context.drawLayer {deposit in
            deposit.clip(to:path)
            deposit.addFilter(.blur(radius:2.2))
            deposit.stroke(path,with:.color(palette.shoreDark.opacity(0.3)),style:StrokeStyle(lineWidth:5,lineCap:.round,lineJoin:.round))
        }
        var land=context;land.clip(to:path)
        var rng=SeededRNG(seed:seed)
        for i in 0..<18 {
            let center=CGPoint(x:bounds.minX+rng.unit()*bounds.width,y:bounds.minY+rng.unit()*bounds.height),r=50+rng.unit()*130
            land.fill(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r/2,width:r*2,height:r)),with:.radialGradient(Gradient(colors:[colors[i%colors.count].opacity(0.1),.clear]),center:center,startRadius:0,endRadius:r*0.48))
        }
        var exclusions=Path()
        var ridges:[(CGPoint,Double,Double,Bool)]=[]
        for (index,polygon) in polygons.enumerated() {
            let b=AtlasWorldWater.coast(polygon).boundingRect
            guard b.width>70,b.height>60 else{continue}
            let count=max(2,min(14,Int(b.width*b.height/22000)))
            for i in 0..<count {
                let high=i%4==0,w=(high ? 92:42)+rng.unit()*(high ? 30:24),h=high ? 30+rng.unit()*12:13+rng.unit()*9
                let x=b.minX+b.width*(0.15+rng.unit()*0.7),y=b.minY+b.height*(i%2==0 ? 0.25:0.78)+rng.unit()*15
                let p=CGPoint(x:x,y:y)
                if path.contains(p) {ridges.append((p,w,h,high));exclusions.addEllipse(in:CGRect(x:x-w*0.6,y:y-h*1.2,width:w*1.2,height:h*2))}
            }
            var roads=land;roads.clip(to:exclusions,options:.inverse)
            let cy=b.midY+Double(index%3)*6
            var road=Path();road.move(to:CGPoint(x:b.minX-10,y:cy+35))
            road.addCurve(to:CGPoint(x:b.maxX+10,y:cy-30),control1:CGPoint(x:b.minX+b.width*0.28,y:cy-50),control2:CGPoint(x:b.minX+b.width*0.68,y:cy+55))
            self.road(road,context:&roads,palette:palette,width:4.8)
            var branch=Path();branch.move(to:CGPoint(x:b.midX,y:cy));branch.addCurve(to:CGPoint(x:b.midX+b.width*0.15,y:b.maxY),control1:CGPoint(x:b.midX-30,y:cy+40),control2:CGPoint(x:b.midX+70,y:b.maxY-40))
            self.road(branch,context:&roads,palette:palette,width:3.8)
        }
        for (i,r) in ridges.enumerated() {ridge(at:r.0,width:r.1,height:r.2,seed:seed+UInt64(i),highland:r.3,context:&land,palette:palette)}
        for _ in 0..<Int(min(1600,bounds.width*bounds.height/550)) {
            let x=bounds.minX+rng.unit()*bounds.width,y=bounds.minY+rng.unit()*bounds.height
            var grass=Path();grass.move(to:CGPoint(x:x,y:y));grass.addQuadCurve(to:CGPoint(x:x-2.2,y:y-3.4),control:CGPoint(x:x-1.6,y:y-1.2));grass.move(to:CGPoint(x:x+2.4,y:y));grass.addQuadCurve(to:CGPoint(x:x+1.4,y:y-2.6),control:CGPoint(x:x+2.4,y:y-1.4))
            land.stroke(grass,with:.color(palette.ink.opacity(0.3)),lineWidth:0.5)
        }
        if !desert {
            for i in 0..<max(2,Int(min(22,bounds.width*bounds.height/20000))) {
                let p=CGPoint(x:bounds.minX+rng.unit()*bounds.width,y:bounds.minY+rng.unit()*bounds.height)
                if ReferenceTreeArt.fits(at:p,in:path) && !exclusions.contains(p) {ReferenceTreeArt.draw(at:p,pine:i%3 != 0,night:palette.night,context:&land)}
            }
        }
        context.stroke(path,with:.color(palette.ink.opacity(0.85)),style:StrokeStyle(lineWidth:1.05,lineJoin:.round))
    }
}
