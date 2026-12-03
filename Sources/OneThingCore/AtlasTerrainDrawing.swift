import SwiftUI

enum AtlasTerrainDrawing {
    private static let paperTexture:CGImage = {
        let w=384,h=384
        var pixels=[UInt8](repeating:0,count:w*h*4),state:UInt32=813
        for i in 0..<w*h {
            state ^= state << 13;state ^= state >> 17;state ^= state << 5
            let light=state&1==0,rgb:[UInt8]=light ? [255,248,230]:[104,82,52]
            for c in 0..<3 {pixels[i*4+c]=rgb[c]}
            pixels[i*4+3]=UInt8((state>>24)%11)
        }
        return CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),provider:CGDataProvider(data:Data(pixels) as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
    }()
    static func drawPaper(context:inout GraphicsContext,bounds:CGRect=CGRect(x:0,y:0,width:960,height:600)){
        guard !bounds.isEmpty else{return}
        for y in stride(from:floor(bounds.minY/192)*192,to:bounds.maxY,by:192) {
            for x in stride(from:floor(bounds.minX/192)*192,to:bounds.maxX,by:192) {
                context.draw(Image(decorative:paperTexture,scale:2),in:CGRect(x:x,y:y,width:192,height:192))
            }
        }
    }
    static func draw(context:inout GraphicsContext,palette:AtlasPalette,drawWater:Bool=true,drawBuildings:Bool=true,visibleShores:Set<Int>?=nil,drawBridges:Bool=true,hiddenCoasts:Set<Int>=[]){
        let shores=AtlasGeography.shared.shores.enumerated().filter{visibleShores?.contains($0.offset) ?? true}
        var land=Path();shores.forEach{land.addPath(AtlasWorldWater.coast($0.element))}
        if drawWater {AtlasWorldWater.draw(context:&context,land:land,bounds:CGRect(x:0,y:0,width:960,height:600),palette:palette)}
        for (i,shore) in shores {
            AtlasRelief.landscape(polygons:[shore],seed:UInt64(i+41),desert:false,context:&context,palette:palette)
        }
        var scenery=context;scenery.clip(to:land)
        let trees=[CGPoint(x:203,y:83),CGPoint(x:242,y:203),CGPoint(x:519,y:178),CGPoint(x:800,y:30),CGPoint(x:751,y:147),CGPoint(x:170,y:338),CGPoint(x:879,y:552),CGPoint(x:595,y:560)]
        for (i,p) in trees.enumerated() where ReferenceTreeArt.fits(at:p,in:land) {ReferenceTreeArt.draw(at:p,pine:i%3 != 0,night:palette.night,context:&scenery)}
        if drawBuildings {
            let villageMeshes=["cottage","townhouse","longhouse","cottage"]
            for (i,p) in [CGPoint(x:270,y:273),CGPoint(x:589,y:310),CGPoint(x:755,y:156),CGPoint(x:602,y:485)].enumerated(){
                for j in 0..<4 {var c=scenery;c.translateBy(x:p.x+Double(j%2)*33,y:p.y+Double(j/2)*30);LittleCityArt.draw(villageMeshes[(i+j)%4],at:.zero,rotation:(i+j)%4,roof:AchievementAtlas.roofs[(i+j)%5],night:palette.night,unit:13,context:&c)}
            }
        }
    }
    static func drawHill(_ origin:CGPoint,width:Double,height:Double,seed:UInt64,context:inout GraphicsContext,palette:AtlasPalette){
        AtlasRelief.ridge(at:origin,width:width,height:height,seed:seed,context:&context,palette:palette)
    }
}
