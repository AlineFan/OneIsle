import Foundation

/// Fixed geography, shared by the pen drawing and route collision checks.
struct AtlasGeography {
    static let shared = AtlasGeography()
    static let columns = 481, rows = 301, cell = 2.0
    let shores: [[CGPoint]]
    let land: [Bool]
    let distance: [Double]
    let contours: [[CGPoint]]
    /// Near-shore wave lines for the drawn scenery only (shores 0-2 stay undrawn legacy).
    let sceneryContours: [[CGPoint]]
    let bridges: [(AtlasPoint, AtlasPoint)] = [
        (AtlasPoint(x:455,y:377),AtlasPoint(x:480,y:430)),
        (AtlasPoint(x:628,y:218),AtlasPoint(x:682,y:231))
    ]
    init() {
        // The coast is authored as a map, then given deterministic, small pen irregularities.
        let outlines: [[(Double,Double)]] = [
            [(-40,355),(-20,320),(24,320),(57,287),(94,280),(120,254),(146,256),(132,228),(146,197),(169,188),(191,201),(215,186),(240,186),(254,168),(282,157),(314,164),(327,189),(310,209),(327,220),(354,204),(369,172),(396,153),(432,143),(430,123),(451,112),(480,119),(518,107),(548,105),(550,84),(568,62),(599,59),(624,71),(654,84),(668,104),(651,125),(646,157),(619,178),(611,200),(633,218),(618,234),(585,239),(558,226),(540,244),(524,259),(497,263),(480,271),(494,281),(520,272),(544,261),(575,249),(601,254),(623,267),(659,268),(691,282),(706,307),(690,328),(659,338),(644,358),(608,375),(578,378),(558,361),(527,351),(511,357),(500,380),(479,391),(447,387),(425,403),(397,409),(382,435),(357,450),(334,438),(330,414),(312,400),(284,397),(253,407),(228,422),(222,440),(241,447),(228,466),(208,478),(181,472),(154,493),(125,500),(98,514),(82,504),(83,483),(61,474),(40,483),(22,462),(-20,465)],
            [(72,640),(99,579),(122,558),(143,548),(166,532),(207,530),(235,516),(265,491),(289,473),(294,454),(313,448),(330,469),(325,486),(349,500),(374,489),(392,462),(410,449),(435,439),(453,415),(477,407),(502,411),(529,398),(550,406),(571,399),(601,405),(632,393),(652,385),(677,386),(705,369),(732,362),(753,378),(785,375),(811,365),(843,373),(865,364),(902,376),(942,369),(990,352),(1000,640)],
            [(618,206),(650,187),(661,165),(677,150),(690,132),(712,125),(718,109),(700,99),(702,81),(684,70),(699,49),(729,40),(752,24),(785,19),(810,29),(830,52),(835,74),(857,86),(881,103),(880,125),(862,139),(842,148),(824,167),(833,183),(817,201),(795,209),(792,226),(817,235),(849,239),(869,256),(873,283),(865,311),(838,328),(804,319),(781,328),(749,312),(751,290),(731,275),(701,268),(677,248),(657,237),(634,231)],
            [(893,195),(901,173),(922,165),(925,150),(901,142),(913,117),(903,95),(920,72),(949,65),(979,51),(1000,297),(971,310),(937,327),(906,318),(899,296),(910,276),(898,256),(878,245),(881,221)],
            [(5,168),(21,138),(53,119),(68,96),(94,95),(108,110),(133,96),(146,79),(175,72),(198,55),(221,45),(230,25),(259,20),(290,24),(313,42),(307,60),(283,70),(275,92),(251,105),(228,115),(216,133),(191,143),(162,151),(139,157),(121,174),(89,170),(64,183),(27,184)],
            [(8,72),(19,43),(35,23),(58,10),(70,17),(64,35),(49,45),(44,66),(24,82),(9,86)],
            [(55,76),(66,62),(83,57),(98,43),(119,39),(125,48),(107,60),(101,74),(79,83)],
            [(344,61),(357,43),(375,37),(387,47),(403,51),(411,65),(396,77),(378,83),(364,90),(345,82)],
            [(407,34),(412,22),(432,16),(450,21),(446,32),(423,43)],
            [(447,53),(459,42),(475,39),(482,47),(471,59),(454,62)],
            [(878,31),(891,18),(911,11),(924,13),(919,27),(903,36),(889,41)],
            [(263,510),(274,493),(281,472),(294,468),(301,482),(295,501),(282,524),(266,530)],
            [(516,388),(526,377),(546,378),(551,388),(539,395),(523,397)],
            [(835,334),(843,317),(854,314),(863,322),(859,339),(847,350)],
            [(29,259),(34,243),(54,229),(71,233),(77,250),(67,269),(47,281),(32,276)]
        ]
        shores = outlines.enumerated().map { index, outline in
            let p=outline.map{CGPoint(x:$0.0,y:$0.1)}
            var result:[CGPoint]=[]
            for i in p.indices {
                let a=p[(i+p.count-1)%p.count],b=p[i],c=p[(i+1)%p.count],d=p[(i+2)%p.count]
                let count=max(4,Int(hypot(c.x-b.x,c.y-b.y)/2))
                for j in 0..<count {
                    let t=Double(j)/Double(count),t2=t*t,t3=t2*t
                    func value(_ a:Double,_ b:Double,_ c:Double,_ d:Double)->Double { 0.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t2+(-a+3*b-3*c+d)*t3) }
                    let x=value(a.x,b.x,c.x,d.x),y=value(a.y,b.y,c.y,d.y)
                    let ripple=0.85*sin(x*0.7+y*0.37)+0.6*sin(x*1.6-y*0.9+Double(index))
                    let length=max(1,hypot(c.x-b.x,c.y-b.y))
                    result.append(CGPoint(x:x-(c.y-b.y)/length*ripple,y:y+(c.x-b.x)/length*ripple))
                }
            }
            return result
        }
        // Scanline rasterization keeps both generation and collision queries inexpensive.
        let mask=Self.rasterize(shores)
        land=mask
        // Exact Euclidean distance avoids the octagonal rings of a chamfer transform.
        let field=Self.distanceField(mask:mask,ripple:true)
        distance=field
        // Isolines follow every island and channel instead of a repeated wave pattern.
        contours=Self.isolines(field:field,maxLevel:110)
        sceneryContours=Self.isolines(field:Self.distanceField(mask:Self.rasterize(Array(shores.dropFirst(3))),ripple:true),maxLevel:52)
    }
    static func rasterize(_ polygons:[[CGPoint]],origin:CGPoint = .zero,cell:Double = Self.cell,columns:Int = Self.columns,rows:Int = Self.rows)->[Bool] {
        let w=columns,h=rows
        var mask=[Bool](repeating:false,count:w*h)
        for polygon in polygons {
            for row in 0..<h {
                let y=origin.y+Double(row)*cell
                var crossings:[Double]=[]
                for i in polygon.indices {
                    let a=polygon[i],b=polygon[(i+1)%polygon.count]
                    if (a.y>y) != (b.y>y) {crossings.append(a.x+(y-a.y)*(b.x-a.x)/(b.y-a.y))}
                }
                crossings.sort()
                for i in stride(from:0,to:crossings.count-1,by:2) {
                    let lo=max(0,Int(ceil((crossings[i]-origin.x)/cell))),hi=min(w-1,Int(floor((crossings[i+1]-origin.x)/cell)))
                    if lo<=hi {for x in lo...hi {mask[row*w+x]=true}}
                }
            }
        }
        return mask
    }
    static func distanceField(mask:[Bool],columns:Int = Self.columns,rows:Int = Self.rows,cell:Double = Self.cell,ripple:Bool)->[Double] {
        let w=columns,h=rows
        func squaredDistance(_ values:[Double])->[Double] {
            let count=values.count
            var sites=[Int](repeating:0,count:count),edges=[Double](repeating:0,count:count+1)
            var k=0;edges[0] = -.infinity;edges[1] = .infinity
            for q in 1..<count {
                var site=sites[k]
                var edge=((values[q]+Double(q*q))-(values[site]+Double(site*site)))/Double(2*(q-site))
                while edge<=edges[k] {
                    k-=1;site=sites[k]
                    edge=((values[q]+Double(q*q))-(values[site]+Double(site*site)))/Double(2*(q-site))
                }
                k+=1;sites[k]=q;edges[k]=edge;edges[k+1] = .infinity
            }
            var output=[Double](repeating:0,count:count);k=0
            for q in 0..<count {
                while edges[k+1]<Double(q) {k+=1}
                let delta=q-sites[k];output[q]=Double(delta*delta)+values[sites[k]]
            }
            return output
        }
        var field=mask.map{$0 ? 0.0 : 1000000.0}
        for y in 0..<h {
            let row=squaredDistance(Array(field[(y*w)..<((y+1)*w)]))
            for x in 0..<w {field[y*w+x]=row[x]}
        }
        for x in 0..<w {
            let column=squaredDistance((0..<h).map{field[$0*w+x]})
            for y in 0..<h {field[y*w+x]=sqrt(column[y])*cell}
        }
        if ripple {for y in 0..<h {for x in 0..<w where !mask[y*w+x] {
            let r=0.55*sin(Double(x)/3.7+Double(y)/5.1)+0.35*sin(Double(y)/2.7-Double(x)/6.3)
            field[y*w+x] += r*min(1,field[y*w+x]/8)
        }}}
        return field
    }
    static func isolines(field:[Double],origin:CGPoint = .zero,cell:Double = Self.cell,columns:Int = Self.columns,rows:Int = Self.rows,maxLevel:Double)->[[CGPoint]] {
        let w=columns,h=rows
        var lines:[[CGPoint]]=[]
        // Geometric spacing: rings sit densest at the shoreline and thin out toward the open sea.
        var level=2.0
        while level<=maxLevel {
            defer {level*=1.25}
            var segments:[CGPoint]=[]
            for y in 0..<(h-1) {for x in 0..<(w-1) {
                let index=y*w+x
                let v0=field[index],v1=field[index+1],v2=field[index+w+1],v3=field[index+w]
                if min(v0,v1,v2,v3)>=level || max(v0,v1,v2,v3)<level {continue}
                let ids=[index,index+1,index+w+1,index+w]
                let coords=[CGPoint(x:origin.x+Double(x)*cell,y:origin.y+Double(y)*cell),CGPoint(x:origin.x+Double(x)*cell+cell,y:origin.y+Double(y)*cell),CGPoint(x:origin.x+Double(x)*cell+cell,y:origin.y+Double(y)*cell+cell),CGPoint(x:origin.x+Double(x)*cell,y:origin.y+Double(y)*cell+cell)]
                var hits:[CGPoint]=[]
                for edge in 0..<4 {
                    let next=(edge+1)%4,a=field[ids[edge]],b=field[ids[next]]
                    if (a<level) != (b<level) {
                        let t=(level-a)/(b-a),p=coords[edge],q=coords[next]
                        hits.append(CGPoint(x:p.x+(q.x-p.x)*t,y:p.y+(q.y-p.y)*t))
                    }
                }
                if hits.count==2 {segments += hits}
                else if hits.count==4 {segments += hits}
            }}
            lines.append(segments)
        }
        return lines
    }
    func index(_ p:AtlasPoint)->Int {min(Self.rows-1,max(0,Int((p.y/2).rounded())))*Self.columns+min(Self.columns-1,max(0,Int((p.x/2).rounded())))}
    func isLand(_ p:AtlasPoint)->Bool {land[index(p)]}
    func shoreDistance(_ p:AtlasPoint)->Double {distance[index(p)]}
    func onBridge(_ p:AtlasPoint)->Bool {
        bridges.contains { a,b in
            let dx=b.x-a.x,dy=b.y-a.y,t=((p.x-a.x)*dx+(p.y-a.y)*dy)/(dx*dx+dy*dy)
            return t>=0 && t<=1 && p.distance(to:.mix(a,b,t))<7
        }
    }
}
