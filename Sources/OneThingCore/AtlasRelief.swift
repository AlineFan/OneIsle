import SwiftUI

/// Open ridge lines and curved strokes follow one slope field; there are no mountain silhouettes.
enum AtlasRelief {
    static func ridge(at origin:CGPoint,width:Double,height:Double,seed:UInt64,highland:Bool=false,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:origin.x,y:origin.y)
        let phase=Double(seed%73)/13
        func ridge(_ t:Double)->CGPoint {
            CGPoint(x:(t-0.5)*width,y:-height*pow(max(0,sin(t*Double.pi)),1.1)*(0.78+0.18*sin(t*13+phase)+0.12*cos(t*25+phase)))
        }
        if highland {
            c.drawLayer {wash in
                wash.addFilter(.blur(radius:9))
                let rect=CGRect(x:-width*0.56,y:-height*1.12,width:width*1.12,height:height*1.8)
                wash.fill(Path(ellipseIn:rect),with:.linearGradient(Gradient(colors:[Theme.color(hex:palette.night ? 0x6B6656:0xDFCBA9),Theme.color(hex:palette.night ? 0x47473F:0xC7AD87).opacity(0.65),.clear]),startPoint:CGPoint(x:0,y:-height),endPoint:CGPoint(x:10,y:height*0.7)))
            }
        }
        let count=max(24,Int(width/2.5))
        for i in 1..<count {
            let t=(Double(i)+0.25*sin(Double(i)*2.8))/Double(count),p=ridge(t),envelope=pow(sin(t*Double.pi),0.7)
            let depth=height*(0.55+0.2*sin(t*7+phase)+0.07*sin(Double(i)*4.7))*envelope
            let drift=depth*0.72
            var hatch=Path();hatch.move(to:p)
            hatch.addCurve(to:CGPoint(x:p.x+drift,y:p.y+depth),control1:CGPoint(x:p.x+drift*0.2,y:p.y+depth*0.36),control2:CGPoint(x:p.x+drift*0.75,y:p.y+depth*0.72))
            c.stroke(hatch,with:.color(palette.ink.opacity(0.7*envelope)),style:StrokeStyle(lineWidth:0.55,lineCap:.round))
            if t>0.18 && t<0.82 && i%5 != 1 {
                for layer in 0..<(highland ? 2:1) {
                    let start=0.25+Double(layer)*0.25+0.08*sin(Double(i)*1.7)
                    let length=min(14,depth*0.44)*(0.8+0.2*cos(Double(i)))
                    let x=p.x+drift*start,y=p.y+depth*start
                    var cross=Path();cross.move(to:CGPoint(x:x-length*0.55,y:y+length*0.6))
                    cross.addQuadCurve(to:CGPoint(x:x+length*0.6,y:y-length*0.65),control:CGPoint(x:x+1,y:y+1))
                    c.stroke(cross,with:.color(palette.ink.opacity(0.48*envelope)),lineWidth:0.5)
                }
            }
        }
        for i in 0..<30 where i%7 != 4 {
            let t=Double(i)/30,a=ridge(t),b=ridge(t+1/30),m=ridge(t+1/60)
            var line=Path();line.move(to:a);line.addQuadCurve(to:b,control:m)
            c.stroke(line,with:.color(palette.ink.opacity(0.8*sin((t+0.02)*Double.pi))),style:StrokeStyle(lineWidth:0.9,lineCap:.round))
        }
    }
    static func road(_ path:Path,context:inout GraphicsContext,palette:AtlasPalette,width:Double=4.5){
        context.drawLayer {soft in
            soft.addFilter(.blur(radius:2.1))
            soft.stroke(path,with:.color(palette.road.opacity(0.32)),style:StrokeStyle(lineWidth:width+5,lineCap:.round,lineJoin:.round))
        }
        for i in 0..<24 {
            let t=Double(i)/24,w=width*(0.9+0.16*sin(t*19)+0.08*cos(t*37))
            context.stroke(path.trimmedPath(from:t,to:min(1,t+1/24+0.003)),with:.color(palette.road.opacity(0.65)),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
        }
        context.stroke(path,with:.color(Theme.color(hex:palette.night ? 0x857B62:0xECE0C0).opacity(0.38)),style:StrokeStyle(lineWidth:width*0.42,lineCap:.round,lineJoin:.round))
    }
    static func landscape(polygons:[[CGPoint]],seed:UInt64,desert:Bool,context:inout GraphicsContext,palette:AtlasPalette){
        var path=Path();polygons.forEach{path.addPath(AtlasWorldWater.coast($0))}
        guard !path.isEmpty else{return}
        let bounds=path.boundingRect
        let colors:[Color]=desert ? [Theme.color(hex:palette.night ? 0x65533E:0xDCC7A4),Theme.color(hex:palette.night ? 0x534637:0xCBB18B)]:[Theme.color(hex:palette.night ? 0x3A4F3D:0xCBD986),palette.grass,Theme.color(hex:palette.night ? 0x263E35:0xA6B863)]
        context.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:bounds.minX,y:bounds.minY),endPoint:CGPoint(x:bounds.maxX,y:bounds.maxY)))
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
            let count=max(2,min(20,Int(b.width*b.height/14000)))
            for i in 0..<count {
                let high=i%4==0,w=min(b.width*0.6,high ? 150:70)+rng.unit()*35,h=high ? 45+rng.unit()*18:18+rng.unit()*15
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
        for _ in 0..<Int(min(900,bounds.width*bounds.height/900)) {
            let x=bounds.minX+rng.unit()*bounds.width,y=bounds.minY+rng.unit()*bounds.height
            var grass=Path();grass.move(to:CGPoint(x:x,y:y));grass.addLine(to:CGPoint(x:x-1.5,y:y-3));grass.move(to:CGPoint(x:x+2,y:y));grass.addLine(to:CGPoint(x:x+1,y:y-2))
            land.stroke(grass,with:.color(palette.ink.opacity(0.22)),lineWidth:0.45)
        }
        if !desert {
            for i in 0..<max(2,Int(min(22,bounds.width*bounds.height/20000))) {
                let p=CGPoint(x:bounds.minX+rng.unit()*bounds.width,y:bounds.minY+rng.unit()*bounds.height)
                if ReferenceTreeArt.fits(at:p,in:path) && !exclusions.contains(p) {ReferenceTreeArt.draw(at:p,pine:i%3 != 0,night:palette.night,context:&land)}
            }
        }
        context.stroke(path,with:.color(palette.ink.opacity(0.65)),style:StrokeStyle(lineWidth:0.8,lineJoin:.round))
    }
}
