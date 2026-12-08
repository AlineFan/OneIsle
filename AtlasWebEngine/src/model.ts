import { terrainFromHeights, generateTerrain, MAT } from '@/terrain/terrain';
export type Point=[number,number];
export type EntityType='achievement'|'milestone'|'checkpoint'|'city'|'origin';
export interface Entity { id:string; type:EntityType; title:string; asset:string; point:Point; progress:number; festive:boolean; rotation:number; route?:Point[]; roof?:number; }
export interface Domain { id:string; name:string; seed:number; polygons:Point[][]; green:number; growth:Point[]; entities:Entity[]; }
export interface WorldState { version:1; origin?:Point; originTitle?:string; domains:Domain[]; active:string; theme:'day'|'night'; }
export interface Frame { x:number; z:number; unit:number; }
export function frame(d:Domain):Frame {
  const points=d.polygons.flat(),xs=points.map(p=>p[0]),zs=points.map(p=>p[1]);
  const minX=Math.min(...xs),maxX=Math.max(...xs),minZ=Math.min(...zs),maxZ=Math.max(...zs);
  return {x:(minX+maxX)/2,z:(minZ+maxZ)/2,unit:Math.max(1,(maxX-minX)/38,(maxZ-minZ)/38)};
}
export function local(p:Point,f:Frame):Point {return [(p[0]-f.x)/f.unit+24,(p[1]-f.z)/f.unit+24];}
export function native(p:Point,f:Frame):Point {return [(p[0]-24)*f.unit+f.x,(p[1]-24)*f.unit+f.z];}
export function contains(p:Point,polygons:Point[][]):boolean {
  return polygons.some(poly=>{let inside=false;for(let i=0,j=poly.length-1;i<poly.length;j=i++){
    const a=poly[i],b=poly[j];if((a[1]>p[1])!==(b[1]>p[1])&&p[0]<(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0])inside=!inside;
  }return inside;});
}
export function terrain(d:Domain) {
  const f=frame(d),generated=generateTerrain(d.seed),heights=new Uint8Array(48*48);
  for(let z=0;z<48;z++)for(let x=0;x<48;x++)if(contains(native([x+.5,z+.5],f),d.polygons))heights[z*48+x]=Math.max(1,Math.min(5,generated.height[z*48+x]));
  const t=terrainFromHeights(d.seed,heights),growth=d.growth.map(p=>local(p,f));
  let land=0,green=0;
  for(let z=0;z<48;z++)for(let x=0;x<48;x++)if(heights[z*48+x]){
    land++;const lush=d.green>=1||growth.some(p=>Math.hypot(x+.5-p[0],z+.5-p[1])<3.5+Math.min(10,d.green*12));
    t.material[z*48+x]=lush ? MAT.grass:MAT.sand;if(lush)green++;
  }
  return {terrain:t,frame:f,green:land ? green/land:0};
}
export function decodeWorld(value:unknown):WorldState {
  const w=value as WorldState;
  const validPoint=(p:unknown):p is Point=>Array.isArray(p)&&p.length===2&&p.every(Number.isFinite);
  if(!w||w.version!==1||!Array.isArray(w.domains)||!['day','night'].includes(w.theme))throw Error('Invalid atlas world');
  if(w.origin&&!validPoint(w.origin))throw Error('Invalid journey origin');
  if(w.originTitle!==undefined&&typeof w.originTitle!=='string')throw Error('Invalid journey origin title');
  const ids=new Set<string>(),entityIDs=new Set<string>();
  for(const d of w.domains){
    if(!d||typeof d.id!=='string'||ids.has(d.id)||!Number.isFinite(d.seed)||!Number.isFinite(d.green)||!Array.isArray(d.entities)||!Array.isArray(d.growth)||!Array.isArray(d.polygons)||!d.polygons.length||d.growth.some(p=>!validPoint(p))||d.polygons.some(poly=>!Array.isArray(poly)||poly.length<3||poly.some(p=>!validPoint(p))))throw Error('Invalid atlas domain');
    for(const e of d.entities){if(!e||typeof e.id!=='string'||entityIDs.has(e.id)||typeof e.asset!=='string'||typeof e.title!=='string'||!Number.isFinite(e.progress)||!Number.isFinite(e.rotation)||!['achievement','milestone','checkpoint','city'].includes(e.type)||!validPoint(e.point))throw Error('Invalid atlas entity');entityIDs.add(e.id);}
    ids.add(d.id);
  }
  if(w.domains.length&&!ids.has(w.active))throw Error('Missing active domain');
  return w;
}
