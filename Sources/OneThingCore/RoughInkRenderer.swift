import SwiftUI

struct AtlasPalette {
    let night: Bool
    var paper: Color { hex(night ? 0x263340 : 0xDFD0A0) }
    var paperLight: Color { hex(night ? 0x63757A : 0xF0E3BA) }
    var grass: Color { hex(night ? 0x455A4C : 0xBFCD75) }
    var grassLight: Color { hex(night ? 0x62705A : 0xCCD68A) }
    var grassShade: Color { hex(night ? 0x2D433D : 0xA9BB61) }
    var water: Color { hex(night ? 0x253E50 : 0xADB790) }
    var waterLight: Color { hex(night ? 0x3A5468 : 0xBDC4A6) }
    var waterDeep: Color { hex(night ? 0x16293A : 0x9CA98B) }
    var waterLine: Color { hex(night ? 0x718B93 : 0x75816B) }
    var shoreDark: Color { hex(night ? 0x122939 : 0x6E7355) }
    var ink: Color { hex(night ? 0x95AFA5 : 0x403B27) }
    var text: Color { hex(night ? 0xF2E5C7 : 0x322D21) }
    var card: Color { hex(night ? 0x1C2C3A : 0xF5EACD) }
    var route: Color { hex(night ? 0xD47755 : 0xA7462E) }
    var road: Color { hex(night ? 0x6E6853 : 0xD4C082) }
    var roofs: [Color] { AchievementAtlas.roofs.map { hex($0).opacity(night ? 0.45 : 1) } }
    private func hex(_ value: UInt32) -> Color { Theme.color(hex: value) }
}

struct RoughInkRenderer {
    static func path(_ points: [CGPoint], seed: UInt64, closed: Bool = false, roughness: Double = 0.65) -> Path {
        guard let first = points.first else { return Path() }
        var p = Path(); p.move(to: first)
        var rng = SeededRNG(seed: seed)
        let sequence = closed ? points + [first] : points
        for i in 1..<sequence.count {
            let a = sequence[i-1], b = sequence[i], length = hypot(b.x-a.x,b.y-a.y)
            let count = max(1, Int(length / 5))
            for n in 1...count {
                let t = Double(n) / Double(count), offset = n == count ? 0 : (rng.unit()*2-1)*roughness
                p.addLine(to: CGPoint(x: a.x+(b.x-a.x)*t-(b.y-a.y)/max(1,length)*offset,
                                     y: a.y+(b.y-a.y)*t+(b.x-a.x)/max(1,length)*offset))
            }
        }
        if closed { p.closeSubpath() }; return p
    }
    static func watercolor(_ points: [CGPoint], color: Color, context: inout GraphicsContext, palette: AtlasPalette, seed: UInt64) {
        context.fill(path(points,seed:seed,closed:true,roughness:0.25),with:.color(color))
        let shifted = points.map { CGPoint(x:$0.x+0.8,y:$0.y-0.8) }
        context.stroke(path(shifted,seed:seed,closed:true),with:.color(palette.ink.opacity(0.65)),lineWidth:0.85)
    }
    static func house(at p:CGPoint,color:Color,context:inout GraphicsContext,palette:AtlasPalette,seed:UInt64) {
        let rgb=NSColor(color).usingColorSpace(.deviceRGB)
        let roof=rgb.map{UInt32($0.redComponent*255)<<16 | UInt32($0.greenComponent*255)<<8 | UInt32($0.blueComponent*255)}
        LittleCityArt.draw("longhouse",at:p,rotation:Int(seed%4),roof:roof,night:palette.night,unit:13,context:&context)
    }
    static func tree(at p: CGPoint, pine: Bool, context: inout GraphicsContext, palette: AtlasPalette, seed: UInt64) {
        ReferenceTreeArt.draw(at:p,pine:pine,night:palette.night,context:&context)
    }
}
