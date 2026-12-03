import SwiftUI

/// Vector ink geometry stays crisp under camera zoom. All roofs share the same upper-left light.
enum AtlasBuildingArt {
    static func face(_ points:[CGPoint],color:Color,context:inout GraphicsContext,palette:AtlasPalette,hatch:Bool=false){
        let p=RoughInkRenderer.path(points,seed:91,closed:true,roughness:0.22)
        context.fill(p,with:.color(color));context.stroke(p,with:.color(palette.ink.opacity(0.86)),style:StrokeStyle(lineWidth:0.65,lineJoin:.round))
        if hatch {
            var c=context;c.clip(to:p);let b=p.boundingRect
            for y in stride(from:b.minY,to:b.maxY+10,by:2.5) {var line=Path();line.move(to:CGPoint(x:b.minX-3,y:y));line.addLine(to:CGPoint(x:b.maxX+3,y:y+9));c.stroke(line,with:.color(palette.ink.opacity(0.45)),lineWidth:0.42)}
        }
    }
}
