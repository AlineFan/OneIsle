import Foundation

enum AtlasDomainGeometry {
    static func make(id:UUID=UUID(),name:String,accent:UInt32,center:AtlasPoint,rx:Double,ry:Double,seed:UInt64,template:Int?=nil)->MapDomain {
        let outline:[AtlasPoint]
        if let template {
            let shore=AtlasGeography.shared.shores[[0,2,1][template%3]]
            let xs=shore.map(\.x),ys=shore.map(\.y)
            let left=xs.min()!,right=xs.max()!,top=ys.min()!,bottom=ys.max()!
            outline=stride(from:0,to:shore.count,by:max(1,shore.count/192)).map{i in
                AtlasPoint(x:center.x+(shore[i].x-(left+right)/2)/(right-left)*rx*2,y:center.y+(shore[i].y-(top+bottom)/2)/(bottom-top)*ry*2)
            }
        } else {
            var rng=SeededRNG(seed:seed)
            let phases=(0..<4).map{_ in rng.unit()*Double.pi*2}
            outline=(0..<192).map{i in
                let a=Double(i)/192*Double.pi*2
                let r=1+0.14*sin(a*2+phases[0])+0.09*sin(a*3+phases[1])+0.06*sin(a*5+phases[2])+0.03*cos(a*7+phases[3])
                return AtlasPoint(x:center.x+cos(a)*rx*r+sin(a*71)*0.7,y:center.y+sin(a)*ry*r+cos(a*59)*0.7)
            }
        }
        return MapDomain(id:id,name:name,accent:accent,center:center,radiusX:rx,radiusY:ry,seed:seed,outline:outline)
    }
    static func archipelago(id:UUID,name:String,accent:UInt32,center:AtlasPoint,seed:UInt64)->MapDomain {
        var rng=SeededRNG(seed:seed)
        let rx=320+rng.unit()*120,ry=210+rng.unit()*85,rotation=rng.unit()*Double.pi
        let phases=(0..<4).map{_ in rng.unit()*Double.pi*2}
        func transform(_ x:Double,_ y:Double)->AtlasPoint {
            AtlasPoint(x:center.x+x*cos(rotation)-y*sin(rotation),y:center.y+x*sin(rotation)+y*cos(rotation))
        }
        let outline=(0..<256).map { i -> AtlasPoint in
            let a=Double(i)/256*Double.pi*2
            let r=1+0.26*sin(a*3+phases[0])+0.18*sin(a*5+phases[1])+0.09*sin(a*9+phases[2])+0.035*sin(a*17+phases[3])
            let x=cos(a)*rx*r
            let y=sin(a)*ry*r+sin(x/rx*2.8+phases[3])*ry*0.35
            return transform(x+sin(a*67)*1.1,y+cos(a*73)*1.1)
        }
        let count=2+Int(rng.unit()*3)
        var islands:[[AtlasPoint]]=[]
        for i in 0..<count {
            let x=(-0.7+Double(i)/Double(max(1,count-1))*1.4)*rx
            let y=(i%2==0 ? -1.0:1.0)*(ry*2.15+45+rng.unit()*30)
            let length=48+rng.unit()*30,width=29+rng.unit()*15,phase=rng.unit()*6.28
            islands.append((0..<96).map { j in
                let a=Double(j)/96*Double.pi*2,r=1+0.14*sin(a*3+phase)+0.08*cos(a*5+phase)
                return transform(x+cos(a)*length*r,y+sin(a)*width*r)
            })
        }
        let points=outline+islands.flatMap{$0}
        return MapDomain(id:id,name:name,accent:accent,center:center,
            radiusX:points.map{abs($0.x-center.x)}.max()!,radiusY:points.map{abs($0.y-center.y)}.max()!,
            seed:seed,outline:outline,islands:islands,desert:true)
    }
    static func contains(_ point:AtlasPoint,in domain:MapDomain)->Bool {
        domain.landPolygons.contains{contains(point,in:$0)}
    }
    static func contains(_ p:AtlasPoint,in polygon:[AtlasPoint])->Bool {
        guard polygon.count>=3 else{return false}
        var inside=false,j=polygon.count-1
        for i in polygon.indices {
            let a=polygon[i],b=polygon[j]
            if (a.y>p.y) != (b.y>p.y),p.x<(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x {inside.toggle()}
            j=i
        }
        return inside
    }
    static func snap(_ p:AtlasPoint,inside domain:MapDomain)->AtlasPoint {
        if contains(p,in:domain){return p}
        var anchor=domain.center
        if !contains(anchor,in:domain.outline) {
            anchor=domain.outline.map{AtlasPoint.mix($0,domain.center,0.3)}.first{contains($0,in:domain.outline)} ?? domain.outline[0]
        }
        let nearest=domain.outline.min{$0.distance(to:p)<$1.distance(to:p)}!
        for t in stride(from:0.18,through:1.0,by:0.1) {
            let candidate=AtlasPoint.mix(nearest,anchor,t)
            if contains(candidate,in:domain.outline){return candidate}
        }
        return anchor
    }
    static func link(_ a:MapDomain,_ b:MapDomain)->DomainLink {
        var pair=(a.outline[0],b.outline[0]),distance=Double.infinity
        for x in a.outline {for y in b.outline {let d=x.distance(to:y);if d<distance {pair=(x,y);distance=d}}}
        return DomainLink(from:a.id,to:b.id,a:pair.0,b:pair.1)
    }
    static func route(from start:AtlasPoint,to end:AtlasPoint,in domain:MapDomain,seed:UInt64)->AtlasRoute {
        let a=snap(start,inside:domain),b=snap(end,inside:domain)
        if a.distance(to:b)<0.01 {return AtlasRoute(samples:[a])}
        func clear(_ a:AtlasPoint,_ b:AtlasPoint)->Bool {
            let n=max(1,Int(ceil(a.distance(to:b)/3)))
            return (0...n).allSatisfy{contains(.mix(a,b,Double($0)/Double(n)),in:domain.outline)}
        }
        var anchors=[a,b]
        if !clear(a,b) {
            let n=56,bounds=domain.bounds,cellX=bounds.width/Double(n),cellY=bounds.height/Double(n)
            func point(_ i:Int)->AtlasPoint {AtlasPoint(x:bounds.minX+(Double(i%n)+0.5)*cellX,y:bounds.minY+(Double(i/n)+0.5)*cellY)}
            let land=(0..<(n*n)).map{contains(point($0),in:domain.outline)}
            let candidates=(0..<(n*n)).filter{land[$0]}
            guard let first=candidates.filter({clear(a,point($0))}).min(by:{point($0).distance(to:a)<point($1).distance(to:a)}),let last=candidates.filter({clear(b,point($0))}).min(by:{point($0).distance(to:b)<point($1).distance(to:b)}) else{return AtlasRoute(samples:[a])}
            var queue=MinHeap(),cost=[Double](repeating:.infinity,count:n*n),parent=[Int](repeating:-1,count:n*n)
            cost[first]=0;queue.push(index:first,priority:0,distance:0)
            while let node=queue.pop() {
                if node.index==last {break}
                if node.distance>cost[node.index] {continue}
                let x=node.index%n,y=node.index/n
                for dy in -1...1 {for dx in -1...1 where dx != 0 || dy != 0 {
                    let nx=x+dx,ny=y+dy
                    guard nx>=0,nx<n,ny>=0,ny<n else{continue}
                    let next=ny*n+nx
                    guard land[next],clear(point(node.index),point(next)) else{continue}
                    let p=point(next),noise=1.2+abs(WindingRouteGenerator.noise(x:p.x/60,y:p.y/60,seed:seed))
                    let value=node.distance+point(node.index).distance(to:p)*noise
                    if value<cost[next] {cost[next]=value;parent[next]=node.index;queue.push(index:next,priority:value+p.distance(to:b),distance:value)}
                }}
            }
            guard cost[last].isFinite else{return AtlasRoute(samples:[a])}
            var chain=[b],cursor=last
            while cursor != first {chain.append(point(cursor));cursor=parent[cursor]}
            chain.append(point(first));chain.append(a);chain.reverse()
            anchors=[a];var i=0
            while i<chain.count-1 {
                var j=chain.count-1
                while j>i+1 && !clear(chain[i],chain[j]) {j-=1}
                anchors.append(chain[j]);i=j
            }
        }
        var dense=[a]
        for i in 1..<anchors.count {
            let p=anchors[i-1],q=anchors[i],length=p.distance(to:q),steps=max(12,Int(length/2))
            var amplitude=min(28,length*0.17),candidate:[AtlasPoint]=[]
            for _ in 0..<12 {
                candidate=(0...steps).map{j in
                    let t=Double(j)/Double(steps),base=AtlasPoint.mix(p,q,t)
                    let wave=sin(t*Double.pi*2)*sin(t*Double.pi)*amplitude
                    return AtlasPoint(x:base.x-(q.y-p.y)/max(1,length)*wave,y:base.y+(q.x-p.x)/max(1,length)*wave)
                }
                if zip(candidate,candidate.dropFirst()).allSatisfy({clear($0,$1)}) {break}
                amplitude*=0.5
            }
            dense += candidate.dropFirst()
        }
        var lengths=[0.0]
        for i in 1..<dense.count {lengths.append(lengths.last!+dense[i-1].distance(to:dense[i]))}
        let total=lengths.last!,count=1025
        var cursor=1
        let samples=(0..<count).map{i -> AtlasPoint in
            let target=Double(i)/Double(count-1)*total
            while cursor<dense.count-1 && lengths[cursor]<target {cursor+=1}
            return .mix(dense[cursor-1],dense[cursor],(target-lengths[cursor-1])/max(0.000001,lengths[cursor]-lengths[cursor-1]))
        }
        return AtlasRoute(samples:samples)
    }
}
