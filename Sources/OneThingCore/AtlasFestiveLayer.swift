import SwiftUI

struct AtlasFestiveLayer:View {
    let world:AchievementAtlas
    let camera:AtlasCamera
    let theme:AtlasThemeMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var fixedTime:Double?=nil
    var body:some View {
        let land=AtlasWorldWater.path(domains:world.domains)
        TimelineView(.animation(minimumInterval:1.0/15,paused:reduceMotion || fixedTime != nil)){timeline in
            Canvas {context,size in
                let palette=AtlasPalette(night:theme == .night),time=reduceMotion ? 0:(fixedTime ?? timeline.date.timeIntervalSinceReferenceDate)
                context.translateBy(x:size.width/2,y:size.height/2);context.scaleBy(x:camera.zoom,y:camera.zoom);context.translateBy(x:-camera.center.x,y:-camera.center.y)
                if palette.night {
                    var sea=context;sea.clip(to:land,options:.inverse)
                    for a in world.achievements where a.isPlaced && a.kind == .lighthouse {
                        let origin=CGPoint(x:a.position.x,y:a.position.y-64)
                        sea.fill(Self.beam(at:origin,time:time),with:.radialGradient(Gradient(colors:[Theme.color(hex:0xFFE2A0).opacity(0.28),.clear]),center:origin,startRadius:0,endRadius:280))
                    }
                }
                guard world.festiveEnabled else{return}
                for domain in world.domains {
                    let buildings=world.achievements.filter{$0.domainID==domain.id && $0.isPlaced && !$0.kind.isPlant}.prefix(10)
                    let anchors=buildings.map(\.position)+world.checkpoints.filter{$0.domainID==domain.id}.map(\.position)
                    for pair in zip(anchors,anchors.dropFirst()) where pair.0.distance(to:pair.1)<190 {
                        Self.garland(from:CGPoint(x:pair.0.x,y:pair.0.y-25),to:CGPoint(x:pair.1.x,y:pair.1.y-25),time:time,context:&context,palette:palette)
                    }
                    for p in anchors {Self.wreath(at:CGPoint(x:p.x,y:p.y-9),context:&context,palette:palette)}
                    for marker in world.checkpoints.filter({$0.domainID==domain.id && $0.completed}).prefix(2) {
                        let p=CGPoint(x:marker.position.x+43,y:marker.position.y+13)
                        if land.contains(p) {
                            Self.tree(at:p,time:time,context:&context,palette:palette)
                            var stall=context;stall.translateBy(x:p.x+28,y:p.y+18);Self.stall(context:&stall,palette:palette)
                        }
                    }
                    if let shore=domain.outline.first {
                        let dx=shore.x-domain.center.x,dy=shore.y-domain.center.y,length=max(1,hypot(dx,dy))
                        let p=CGPoint(x:shore.x+dx/length*27,y:shore.y+dy/length*27)
                        if !land.contains(p) {
                            var boat=context;boat.translateBy(x:p.x,y:p.y)
                            var hull=Path();hull.move(to:CGPoint(x:-13,y:0));hull.addQuadCurve(to:CGPoint(x:14,y:0),control:CGPoint(x:0,y:12));hull.addQuadCurve(to:CGPoint(x:-13,y:0),control:CGPoint(x:0,y:-7));boat.fill(hull,with:.color(Theme.color(hex:0xC79D66)));boat.stroke(hull,with:.color(palette.ink),lineWidth:0.7)
                            for x in [-6.0,0,6] {var seat=Path();seat.move(to:CGPoint(x:x,y:-2));seat.addLine(to:CGPoint(x:x,y:4));boat.stroke(seat,with:.color(palette.ink),lineWidth:0.7)}
                        }
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    static func beam(at p:CGPoint,time:Double)->Path {
        let a=time*0.12
        var path=Path();path.move(to:p)
        for angle in [a-0.13,a+0.13] {path.addLine(to:CGPoint(x:p.x+cos(angle)*280,y:p.y+sin(angle)*160))}
        path.closeSubpath();return path
    }
    static func garland(from a:CGPoint,to b:CGPoint,time:Double,context:inout GraphicsContext,palette:AtlasPalette){
        let length=hypot(b.x-a.x,b.y-a.y),sag=min(14,length*0.12)
        func point(_ t:Double)->CGPoint {CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t+sag*(cosh(1)-cosh(t*2-1))/(cosh(1)-1))}
        var line=Path();line.move(to:a)
        for i in 1...32 {let t=Double(i)/32;line.addQuadCurve(to:point(t),control:point(t-1/64))}
        context.stroke(line,with:.color(palette.ink.opacity(0.75)),lineWidth:0.55)
        let colors:[UInt32]=[0xD66335,0xD9A03C,0x477CA3,0x67B858]
        for i in 1..<max(2,Int(length/9)) {
            let p=point(Double(i)/Double(max(2,Int(length/9))))
            if palette.night {
                let glow=Path(ellipseIn:CGRect(x:p.x-6,y:p.y-4,width:12,height:12))
                context.fill(glow,with:.radialGradient(Gradient(colors:[Color.yellow.opacity(0.25),.clear]),center:p,startRadius:0,endRadius:6))
                context.fill(Path(ellipseIn:CGRect(x:p.x-1,y:p.y,width:2,height:3)),with:.color(Theme.color(hex:0xFFE0A2)))
            } else {
                var flag=Path();flag.move(to:CGPoint(x:p.x-2.5,y:p.y));flag.addLine(to:CGPoint(x:p.x+2.5,y:p.y));flag.addLine(to:CGPoint(x:p.x+sin(time*0.7+Double(i))*1.2,y:p.y+6));flag.closeSubpath();context.fill(flag,with:.color(Theme.color(hex:colors[i%4])));context.stroke(flag,with:.color(palette.ink.opacity(0.7)),lineWidth:0.35)
            }
        }
    }
    static func wreath(at p:CGPoint,context:inout GraphicsContext,palette:AtlasPalette){
        context.stroke(Path(ellipseIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6)),with:.color(Theme.color(hex:0x345E30)),lineWidth:1.6)
        context.fill(Path(ellipseIn:CGRect(x:p.x-1,y:p.y+1,width:2,height:2)),with:.color(Theme.color(hex:0xC84B35)))
        let lantern=CGRect(x:p.x+6,y:p.y-1,width:3,height:4);context.fill(Path(lantern),with:.color(Theme.color(hex:palette.night ? 0xFFD991:0xD9A03C)));context.stroke(Path(lantern),with:.color(palette.ink),lineWidth:0.5)
    }
    static func tree(at p:CGPoint,time:Double,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:p.x,y:p.y)
        if palette.night {c.fill(Path(ellipseIn:CGRect(x:-30,y:-10,width:60,height:25)),with:.radialGradient(Gradient(colors:[Color.yellow.opacity(0.15),.clear]),center:.zero,startRadius:0,endRadius:30))}
        var tree=c;tree.scaleBy(x:1.35,y:1.35);ReferenceTreeArt.draw(at:.zero,pine:true,night:palette.night,context:&tree)
        for i in 0..<12 {let y = -12-Double(i)*4.7,x=sin(Double(i)*1.9)*(17-Double(i)*1.25);let point=CGPoint(x:x,y:y)
            c.fill(Path(ellipseIn:CGRect(x:x-1.3,y:y-1.3,width:2.6,height:2.6)),with:.color(Theme.color(hex:i%2==0 ? 0xD66335:0xE8BC54)))
            if palette.night {c.fill(Path(ellipseIn:CGRect(x:x-4,y:y-4,width:8,height:8)),with:.radialGradient(Gradient(colors:[Color.yellow.opacity(0.2+0.1*sin(time+Double(i))),.clear]),center:point,startRadius:0,endRadius:4))}
        }
        var ribbon=Path();ribbon.move(to:CGPoint(x:-3,y:-59));ribbon.addCurve(to:CGPoint(x:12,y:-13),control1:CGPoint(x:26,y:-42),control2:CGPoint(x:-28,y:-28));c.stroke(ribbon,with:.color(Theme.color(hex:0xE8BC54)),lineWidth:0.8)
        var star=Path();for i in 0..<10 {let a=Double(i)*Double.pi/5-Double.pi/2,r=i%2==0 ? 4.5:2,p=CGPoint(x:cos(a)*r,y:-72+sin(a)*r);if i==0{star.move(to:p)}else{star.addLine(to:p)}};star.closeSubpath();c.fill(star,with:.color(Theme.color(hex:0xEDC75B)))
    }
    static func stall(context:inout GraphicsContext,palette:AtlasPalette){
        for x in [-10.0,10] {var pole=Path();pole.move(to:CGPoint(x:x,y:3));pole.addLine(to:CGPoint(x:x,y:-13));context.stroke(pole,with:.color(palette.ink),lineWidth:0.8)}
        for i in 0..<5 {let x = -12+Double(i)*5;AtlasBuildingArt.face([CGPoint(x:x,y:-17),CGPoint(x:x+5,y:-17),CGPoint(x:x+7,y:-10),CGPoint(x:x+2,y:-10)],color:Theme.color(hex:i%2==0 ? 0xD66335:0xF4ECDC),context:&context,palette:palette)}
        context.fill(Path(CGRect(x:-10,y:-2,width:21,height:3)),with:.color(Theme.color(hex:0xB58D61)))
    }
}
