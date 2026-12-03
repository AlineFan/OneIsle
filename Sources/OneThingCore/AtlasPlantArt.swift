import SwiftUI

enum AtlasPlantArt {
    static func draw(_ kind:AchievementKind,at point:CGPoint,seed:UInt64,context:inout GraphicsContext,palette:AtlasPalette){
        var c=context;c.translateBy(x:point.x,y:point.y)
        var rng=SeededRNG(seed:seed)
        if kind == .grass {
            let points=(0..<48).map{i -> CGPoint in let a=Double(i)/48*Double.pi*2,r=1+0.16*sin(a*5)+0.1*cos(a*3);return CGPoint(x:cos(a)*43*r,y:sin(a)*30*r)}
            RoughInkRenderer.watercolor(points,color:palette.grass,context:&c,palette:palette,seed:seed)
            for _ in 0..<65 {let x=(rng.unit()-0.5)*65,y=(rng.unit()-0.5)*40;var p=Path();p.move(to:CGPoint(x:x,y:y));p.addLine(to:CGPoint(x:x-1,y:y-3));c.stroke(p,with:.color(palette.ink.opacity(0.25)),lineWidth:0.4)}
        } else if kind == .birch || kind == .blossom {
            var crown=c
            if kind == .birch {crown.scaleBy(x:0.65,y:1.2)}
            ReferenceTreeArt.draw(at:.zero,pine:false,night:palette.night,context:&crown)
            if kind == .birch {
                var trunk=Path();trunk.move(to:CGPoint(x:0,y:4));trunk.addLine(to:CGPoint(x:-1,y:-16));c.stroke(trunk,with:.color(palette.paper),lineWidth:2.5)
                for y in stride(from:-13.0,to:4.0,by:4) {var line=Path();line.move(to:CGPoint(x:-1.6,y:y));line.addLine(to:CGPoint(x:0.5,y:y+0.5));c.stroke(line,with:.color(palette.ink),lineWidth:0.6)}
            } else {
                for _ in 0..<35 {
                    let a=rng.unit()*Double.pi*2,r=sqrt(rng.unit())
                    let x=cos(a)*15*r,y = -23+sin(a)*11*r
                    c.fill(Path(ellipseIn:CGRect(x:x,y:y,width:2.8,height:2.2)),with:.color(Theme.color(hex:palette.night ? 0xAB8094:0xEAC1C5)))
                }
            }
        } else {
            let color=Theme.color(hex:kind == .daisy ? 0xF5EBCB:(kind == .poppy ? 0xC9563E:0x947BA8))
            for _ in 0..<13 {
                let x=(rng.unit()-0.5)*30,y=(rng.unit()-0.5)*15,h=5+rng.unit()*8
                var stem=Path();stem.move(to:CGPoint(x:x,y:y));stem.addLine(to:CGPoint(x:x+1,y:y-h));c.stroke(stem,with:.color(palette.ink.opacity(0.65)),lineWidth:0.6)
                for j in 0..<5 {let a=Double(j)*Double.pi*2/5;c.fill(Path(ellipseIn:CGRect(x:x+cos(a)*2-1,y:y-h+sin(a)*2-1,width:3,height:kind == .lavender ? 5:3)),with:.color(color))}
                c.fill(Path(ellipseIn:CGRect(x:x,y:y-h,width:2,height:2)),with:.color(Theme.color(hex:0xD5A444)))
            }
        }
    }
}
