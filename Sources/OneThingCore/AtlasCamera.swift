import Foundation

struct AtlasCamera:Equatable {
    var center=AtlasPoint(x:0,y:0)
    var zoom=1.02
    var lod:String {zoom<0.72 ? L("远景"):(zoom<1.65 ? L("中景"):L("近景"))}
    func screen(_ point:AtlasPoint,size:CGSize)->CGPoint {CGPoint(x:(point.x-center.x)*zoom+size.width/2,y:(point.y-center.y)*zoom+size.height/2)}
    func world(_ point:CGPoint,size:CGSize)->AtlasPoint {AtlasPoint(x:(point.x-size.width/2)/zoom+center.x,y:(point.y-size.height/2)/zoom+center.y)}
    func visible(size:CGSize,padding:Double=120)->CGRect {CGRect(x:center.x-size.width/2/zoom-padding,y:center.y-size.height/2/zoom-padding,width:size.width/zoom+padding*2,height:size.height/zoom+padding*2)}
    mutating func zoom(by factor:Double,anchor:CGPoint,size:CGSize){
        let before=world(anchor,size:size);zoom=min(3.0,max(0.48,zoom*factor));let after=world(anchor,size:size)
        center.x+=before.x-after.x;center.y+=before.y-after.y
    }
    static func fit(_ domains:[MapDomain],size:CGSize)->Self {
        let bounds=domains.reduce(CGRect.null){$0.union($1.bounds)}
        return Self(center:AtlasPoint(x:bounds.midX,y:bounds.midY),zoom:min(1.35,max(0.48,min((size.width-80)/max(200,bounds.width),(size.height-150)/max(200,bounds.height)))))
    }
}
