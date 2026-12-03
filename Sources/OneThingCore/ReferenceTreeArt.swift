import SwiftUI

/// Pen-drawn trees matching the hand-inked atlas reference: a scribble-ringed round
/// canopy for broadleaf trees and stacked chevron hatching for conifers.
enum ReferenceTreeArt {
    static func fits(at p:CGPoint,in land:Path)->Bool {
        CGPath(rect:CGRect(x:p.x-21,y:p.y-56,width:43,height:63),transform:nil).subtracting(land.cgPath).isEmpty
    }
    static func draw(at point:CGPoint,pine:Bool,night:Bool,context:inout GraphicsContext) {
        var c=context
        c.translateBy(x:point.x,y:point.y)
        let seed=Double(abs(Int(point.x)*7&+Int(point.y)*13)%977)
        pine ? conifer(seed:seed,night:night,context:&c) : broadleaf(seed:seed,night:night,context:&c)
    }
    private static func shade(_ hex:UInt32,night:Bool)->Color {
        let b=NSColor(Theme.color(hex:hex)).usingColorSpace(.deviceRGB)
        guard let b else{return Theme.color(hex:hex)}
        let f:(CGFloat,CGFloat,CGFloat)=night ? (0.5,0.62,0.7):(1,1,1)
        return Color(red:Double(b.redComponent)*f.0,green:Double(b.greenComponent)*f.1,blue:Double(b.blueComponent)*f.2)
    }
    private static func wobblyRing(center:CGPoint,radius:Double,seed:Double,wobble:Double=0.14)->Path {
        var p=Path()
        for i in 0...24 {
            let a=Double(i)/24*2*Double.pi
            let r=radius*(1+wobble*sin(a*3+seed)+wobble*0.6*sin(a*5-seed*1.7))
            let pt=CGPoint(x:center.x+cos(a)*r,y:center.y+sin(a)*r*0.92)
            i==0 ? p.move(to:pt):p.addLine(to:pt)
        }
        p.closeSubpath();return p
    }
    /// Round canopy: light fill, dark outline, and concentric pen scribbles inside.
    private static func broadleaf(seed:Double,night:Bool,context:inout GraphicsContext) {
        let ink=AtlasPalette(night:night).ink
        var trunk=Path()
        trunk.move(to:CGPoint(x:-1.4,y:1));trunk.addQuadCurve(to:CGPoint(x:-1,y:-8),control:CGPoint(x:-2.2,y:-3))
        trunk.move(to:CGPoint(x:1.4,y:1));trunk.addQuadCurve(to:CGPoint(x:1,y:-8),control:CGPoint(x:2.2,y:-3))
        context.fill(Path(CGRect(x:-1.4,y:-8,width:2.8,height:9)),with:.color(shade(0x6B543A,night:night)))
        context.stroke(trunk,with:.color(ink.opacity(0.85)),style:StrokeStyle(lineWidth:0.8,lineCap:.round))
        let center=CGPoint(x:0,y:-16)
        context.fill(wobblyRing(center:center,radius:13,seed:seed),with:.color(shade(0xA3B95C,night:night)))
        for ring in 1...4 {
            context.stroke(wobblyRing(center:CGPoint(x:center.x+0.8*sin(seed+Double(ring)),y:center.y+0.7*cos(seed*1.3+Double(ring))),radius:13-Double(ring)*2.5,seed:seed+Double(ring)*2.1),with:.color(shade(0x5E7038,night:night).opacity(0.75)),style:StrokeStyle(lineWidth:0.7,lineCap:.round))
        }
        context.stroke(wobblyRing(center:center,radius:13,seed:seed),with:.color(ink.opacity(0.9)),style:StrokeStyle(lineWidth:1,lineJoin:.round))
    }
    /// Conifer: a dark silhouette built from stacked scalloped rows of chevron strokes.
    private static func conifer(seed:Double,night:Bool,context:inout GraphicsContext) {
        let ink=AtlasPalette(night:night).ink
        var trunk=Path();trunk.move(to:CGPoint(x:0,y:1));trunk.addLine(to:CGPoint(x:0,y:-3))
        context.stroke(trunk,with:.color(shade(0x5C4832,night:night)),style:StrokeStyle(lineWidth:1.6,lineCap:.round))
        let rows=6
        let top = -40.0+sin(seed)*1.5
        func rowY(_ row:Int)->Double {top+Double(row)*6.4}
        func rowHW(_ row:Int)->Double {2.2+Double(row)*2.05}
        var silhouette=Path()
        silhouette.move(to:CGPoint(x:0,y:top))
        for row in 1...rows {silhouette.addQuadCurve(to:CGPoint(x:rowHW(row),y:rowY(row)),control:CGPoint(x:rowHW(row)*0.45,y:rowY(row)-2.4))}
        silhouette.addQuadCurve(to:CGPoint(x:-rowHW(rows),y:rowY(rows)),control:CGPoint(x:0,y:rowY(rows)+2))
        for row in stride(from:rows-1,through:1,by:-1) {silhouette.addQuadCurve(to:CGPoint(x:-rowHW(row),y:rowY(row)),control:CGPoint(x:-rowHW(row)*0.45,y:rowY(row)-2.4))}
        silhouette.closeSubpath()
        context.fill(silhouette,with:.color(shade(0x7C9A4E,night:night)))
        context.stroke(silhouette,with:.color(ink.opacity(0.9)),style:StrokeStyle(lineWidth:0.9,lineJoin:.round))
        for row in 1...rows {
            let y=top+Double(row)*6.4,hw=(2.2+Double(row)*2.05)*0.88
            var chevron=Path()
            chevron.move(to:CGPoint(x:-hw,y:y-1.2))
            chevron.addQuadCurve(to:CGPoint(x:0,y:y+2.4),control:CGPoint(x:-hw*0.4,y:y+1.4))
            chevron.addQuadCurve(to:CGPoint(x:hw,y:y-1.2),control:CGPoint(x:hw*0.4,y:y+1.4))
            context.stroke(chevron,with:.color(shade(0x46552E,night:night).opacity(0.8)),style:StrokeStyle(lineWidth:0.65,lineCap:.round))
        }
    }
}
