import SwiftUI

enum FestivalMilestoneArt {
    static func draw(at point:CGPoint,progress:Double,highlighted:Bool,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:point.x,y:point.y)
        if highlighted {c.stroke(Path(ellipseIn:CGRect(x:-30,y:-46,width:60,height:62)),with:.color(palette.route),lineWidth:1.5)}
        var tree=c;tree.scaleBy(x:1.45,y:1.45)
        RoughInkRenderer.tree(at:CGPoint(x:3,y:-5),pine:true,context:&tree,palette:palette,seed:17)
        let ink=palette.ink.opacity(0.85),colors:[UInt32]=[0xC65038,0xD6A23E,0x46769B,0xF0D77C]
        // Two flagpoles and a draped string of pennants mark every milestone from the start.
        for x in [-25.0,25.0] {
            c.stroke(Path{p in p.move(to:CGPoint(x:x,y:7));p.addLine(to:CGPoint(x:x,y:-35))},with:.color(ink),lineWidth:1)
            let flag=Path{p in p.move(to:CGPoint(x:x,y:-35));p.addLine(to:CGPoint(x:x+12,y:-31));p.addLine(to:CGPoint(x:x,y:-26));p.closeSubpath()}
            c.fill(flag,with:.color(Theme.color(hex:0xC65038)));c.stroke(flag,with:.color(ink),lineWidth:0.5)
        }
        let garland=Path{p in p.move(to:CGPoint(x:-25,y:-22));p.addQuadCurve(to:CGPoint(x:25,y:-22),control:CGPoint(x:0,y:-8))}
        c.stroke(garland,with:.color(ink),lineWidth:0.7)
        for i in 0..<8 {
            let x = -22.0+Double(i)*6.2,y = -21+7*(1-pow(x/25,2))
            let pennant=Path{p in p.move(to:CGPoint(x:x-2.5,y:y));p.addLine(to:CGPoint(x:x+2.5,y:y));p.addLine(to:CGPoint(x:x,y:y+6));p.closeSubpath()}
            c.fill(pennant,with:.color(Theme.color(hex:colors[i%4])));c.stroke(pennant,with:.color(ink),lineWidth:0.4)
        }
        for (i,p) in [CGPoint(x:1,y:-35),CGPoint(x:8,y:-28),CGPoint(x:-3,y:-21),CGPoint(x:12,y:-13),CGPoint(x:2,y:-7)].enumerated(){
            c.fill(Path(ellipseIn:CGRect(x:p.x-1.8,y:p.y-1.8,width:3.6,height:3.6)),with:.color(Theme.color(hex:colors[i%4])))
        }
        var star=Path()
        for i in 0..<10 {let a=Double(i)*Double.pi/5-Double.pi/2,r=i%2==0 ? 5.0:2.1,p=CGPoint(x:8+cos(a)*r,y:-44+sin(a)*r);if i==0 {star.move(to:p)} else {star.addLine(to:p)}}
        star.closeSubpath();c.fill(star,with:.color(Theme.color(hex:progress>=1 ? 0xF5CC53:0xD9B45E)));c.stroke(star,with:.color(ink),lineWidth:0.5)
        c.stroke(Path(ellipseIn:CGRect(x:-20,y:5,width:40,height:9)),with:.color(palette.ink.opacity(0.3)),lineWidth:0.8)
        if progress>0 {var ring=Path();ring.addArc(center:CGPoint(x:0,y:9),radius:21,startAngle:.degrees(-180),endAngle:.degrees(-180+180*progress),clockwise:false);c.stroke(ring,with:.color(palette.route),lineWidth:1.5)}
    }
}
