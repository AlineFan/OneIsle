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
    static func cottage(roof:UInt32,context:inout GraphicsContext,palette:AtlasPalette){
        context.fill(Path(ellipseIn:CGRect(x:-22,y:-2,width:52,height:12)),with:.radialGradient(Gradient(colors:[palette.ink.opacity(0.17),.clear]),center:CGPoint(x:4,y:4),startRadius:0,endRadius:28))
        face([CGPoint(x:-22,y:-16),CGPoint(x:8,y:-7),CGPoint(x:8,y:5),CGPoint(x:-22,y:-4)],color:Theme.color(hex:palette.night ? 0x6B6857:0xE5D7BA),context:&context,palette:palette,hatch:true)
        face([CGPoint(x:8,y:-7),CGPoint(x:21,y:-15),CGPoint(x:21,y:-3),CGPoint(x:8,y:5)],color:Theme.color(hex:palette.night ? 0x515447:0xD5C5A6),context:&context,palette:palette,hatch:true)
        let tile=Theme.color(hex:roof).opacity(palette.night ? 0.65:1)
        let left=[CGPoint(x:-25,y:-17),CGPoint(x:-12,y:-31),CGPoint(x:20,y:-21),CGPoint(x:7,y:-7)]
        face(left,color:tile,context:&context,palette:palette)
        face([CGPoint(x:7,y:-7),CGPoint(x:20,y:-21),CGPoint(x:24,y:-15)],color:tile.opacity(0.8),context:&context,palette:palette)
        var roofInk=context;roofInk.clip(to:RoughInkRenderer.path(left,seed:91,closed:true))
        for i in 0..<15 {let x = -25+Double(i)*3;var line=Path();line.move(to:CGPoint(x:x,y:-34));line.addLine(to:CGPoint(x:x-15,y:0));roofInk.stroke(line,with:.color(palette.ink.opacity(0.65)),lineWidth:0.45)}
        var ridge=Path();ridge.move(to:CGPoint(x:-12,y:-31));ridge.addLine(to:CGPoint(x:20,y:-21));context.stroke(ridge,with:.color(palette.paper.opacity(0.9)),lineWidth:1)
        face([CGPoint(x:11,y:-7),CGPoint(x:15,y:-9),CGPoint(x:15,y:0),CGPoint(x:11,y:2)],color:palette.ink.opacity(0.65),context:&context,palette:palette)
        for x in [-15.0,-3] {face([CGPoint(x:x,y:-13),CGPoint(x:x+4,y:-12),CGPoint(x:x+4,y:-8),CGPoint(x:x,y:-9)],color:Theme.color(hex:palette.night ? 0xDAB76E:0x77918F),context:&context,palette:palette)}
        face([CGPoint(x:-7,y:-27),CGPoint(x:-7,y:-36),CGPoint(x:-3,y:-35),CGPoint(x:-3,y:-26)],color:palette.paper,context:&context,palette:palette,hatch:true)
    }
    static func barn(context:inout GraphicsContext,palette:AtlasPalette){
        let field=RoughInkRenderer.path([CGPoint(x:-41,y:1),CGPoint(x:-21,y:-6),CGPoint(x:9,y:-2),CGPoint(x:35,y:3),CGPoint(x:31,y:21),CGPoint(x:9,y:23),CGPoint(x:-23,y:26),CGPoint(x:-43,y:18)],seed:25,closed:true,roughness:1)
        context.drawLayer {wash in wash.addFilter(.blur(radius:1.8));wash.fill(field,with:.color(Theme.color(hex:0xE2C36B).opacity(palette.night ? 0.25:0.65)))}
        for i in 0..<40 {let x = -37+Double(i%20)*3.5,y=Double(i/20)*10+3;var stalk=Path();stalk.move(to:CGPoint(x:x,y:y+7));stalk.addQuadCurve(to:CGPoint(x:x+3,y:y),control:CGPoint(x:x,y:y+3));context.stroke(stalk,with:.color(palette.ink.opacity(0.4)),lineWidth:0.55)}
        var house=context;house.scaleBy(x:1.35,y:1.15);cottage(roof:0xC95236,context:&house,palette:palette)
        let door=[CGPoint(x:-11,y:-11),CGPoint(x:4,y:-7),CGPoint(x:4,y:4),CGPoint(x:-11,y:0)]
        face(door,color:Theme.color(hex:0x876244),context:&context,palette:palette)
        var cross=Path();cross.move(to:door[0]);cross.addLine(to:door[2]);cross.move(to:door[1]);cross.addLine(to:door[3]);cross.move(to:CGPoint(x:-3.5,y:-9));cross.addLine(to:CGPoint(x:-3.5,y:2));context.stroke(cross,with:.color(palette.paper),lineWidth:1)
        face([CGPoint(x:4,y:-29),CGPoint(x:4,y:-39),CGPoint(x:11,y:-37),CGPoint(x:11,y:-27)],color:palette.paper,context:&context,palette:palette,hatch:true)
        face([CGPoint(x:2,y:-39),CGPoint(x:7,y:-44),CGPoint(x:13,y:-37)],color:Theme.color(hex:0xC95236),context:&context,palette:palette)
        for p in [CGPoint(x:-28,y:10),CGPoint(x:26,y:12)] {
            let hay=Path(ellipseIn:CGRect(x:p.x-6,y:p.y-5,width:12,height:10));context.fill(hay,with:.color(Theme.color(hex:0xD9B24E)));context.stroke(hay,with:.color(palette.ink.opacity(0.65)),lineWidth:0.6)
            for i in 1...3 {context.stroke(Path(ellipseIn:CGRect(x:p.x-Double(i),y:p.y-Double(i)*0.6,width:Double(i)*2,height:Double(i)*1.2)),with:.color(palette.ink.opacity(0.35)),lineWidth:0.4)}
        }
        var fence=Path();for i in 0..<5 {let x = -38+Double(i)*7;fence.move(to:CGPoint(x:x,y:18));fence.addLine(to:CGPoint(x:x,y:9))};fence.move(to:CGPoint(x:-38,y:12));fence.addLine(to:CGPoint(x:-10,y:12));context.stroke(fence,with:.color(Theme.color(hex:0x7C5A3B)),lineWidth:0.8)
    }
    static func lighthouse(context:inout GraphicsContext,palette:AtlasPalette){
        var keeper=context;keeper.translateBy(x:24,y:4);keeper.scaleBy(x:0.6,y:0.6);cottage(roof:0x477CA3,context:&keeper,palette:palette)
        var steps=Path();for i in 0..<7 {steps.move(to:CGPoint(x:10+Double(i)*2,y:10+Double(i)));steps.addLine(to:CGPoint(x:16+Double(i)*2,y:9+Double(i)))};context.stroke(steps,with:.color(palette.ink.opacity(0.6)),lineWidth:0.6)
        var tower=Path();tower.move(to:CGPoint(x:-10,y:0));tower.addLine(to:CGPoint(x:-6,y:-55));tower.addQuadCurve(to:CGPoint(x:6,y:-55),control:CGPoint(x:0,y:-59));tower.addLine(to:CGPoint(x:10,y:0));tower.addQuadCurve(to:CGPoint(x:-10,y:0),control:CGPoint(x:0,y:7));tower.closeSubpath()
        context.fill(tower,with:.color(Theme.color(hex:palette.night ? 0xA5A89B:0xF4ECDC)))
        var shade=context;shade.clip(to:tower)
        for y in [-44.0,-23] {shade.fill(Path(CGRect(x:-12,y:y,width:24,height:10)),with:.color(Theme.color(hex:0xC84B35).opacity(palette.night ? 0.6:1)))}
        shade.fill(Path(CGRect(x:0,y:-60,width:12,height:65)),with:.linearGradient(Gradient(colors:[.clear,palette.ink.opacity(0.28)]),startPoint:.zero,endPoint:CGPoint(x:12,y:0)))
        for y in stride(from:-54.0,to:4.0,by:2.4) {var line=Path();line.move(to:CGPoint(x:2,y:y));line.addQuadCurve(to:CGPoint(x:11,y:y-3),control:CGPoint(x:8,y:y+1));shade.stroke(line,with:.color(palette.ink.opacity(0.5)),lineWidth:0.45)}
        context.stroke(tower,with:.color(palette.ink),lineWidth:0.8)
        context.fill(Path(ellipseIn:CGRect(x:-12,y:-58,width:24,height:7)),with:.color(Theme.color(hex:0x4B4B48)))
        face([CGPoint(x:-6,y:-57),CGPoint(x:-6,y:-69),CGPoint(x:6,y:-69),CGPoint(x:6,y:-57)],color:Theme.color(hex:palette.night ? 0xF4CF76:0xA9C3BE),context:&context,palette:palette)
        for x in [-10.0,-5,0,5,10] {var rail=Path();rail.move(to:CGPoint(x:x,y:-54));rail.addLine(to:CGPoint(x:x,y:-61));context.stroke(rail,with:.color(palette.ink),lineWidth:0.7)}
        context.stroke(Path(ellipseIn:CGRect(x:-12,y:-63,width:24,height:6)),with:.color(palette.ink),lineWidth:0.8)
        face([CGPoint(x:-9,y:-69),CGPoint(x:0,y:-78),CGPoint(x:9,y:-69)],color:Theme.color(hex:0x4B4B48),context:&context,palette:palette)
        var rod=Path();rod.move(to:CGPoint(x:0,y:-77));rod.addLine(to:CGPoint(x:0,y:-84));context.stroke(rod,with:.color(palette.ink),lineWidth:0.7)
        if palette.night {context.fill(Path(ellipseIn:CGRect(x:-14,y:-78,width:28,height:28)),with:.radialGradient(Gradient(colors:[Color.yellow.opacity(0.25),.clear]),center:CGPoint(x:0,y:-64),startRadius:0,endRadius:14))}
    }
}
