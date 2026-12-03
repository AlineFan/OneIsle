import {contains,frame,native,type Domain,type Point} from './model';
function edgeDistance(p:Point,a:Point,b:Point){const dx=b[0]-a[0],dy=b[1]-a[1],t=Math.max(0,Math.min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dy)/(dx*dx+dy*dy||1)));return Math.hypot(p[0]-a[0]-dx*t,p[1]-a[1]-dy*t);}
export function coastDistance(p:Point,polygons:Point[][]):number {
  if(contains(p,polygons))return 0;
  let distance=Infinity;for(const poly of polygons)for(let i=0;i<poly.length;i++)distance=Math.min(distance,edgeDistance(p,poly[i],poly[(i+1)%poly.length]));return distance;
}
// Navigation sees every domain, including islands outside the current viewport.
// This mask never becomes terrain geometry: neighbouring islands draw themselves.
export function navigationMask(d:Domain,domains:Domain[]):Uint8Array {
  const f=frame(d),mask=new Uint8Array(48*48),others=domains.filter(n=>n.id!==d.id).map(n=>({polygons:n.polygons,unit:frame(n).unit}));
  for(let z=0;z<48;z++)for(let x=0;x<48;x++){
    const p=native([x+.5,z+.5],f),edge=x<2||x>45||z<2||z>45;
    if(others.some(n=>coastDistance(p,n.polygons)<f.unit*(edge?12:.75)+n.unit*1.5))mask[z*48+x]=1;
  }
  return mask;
}
