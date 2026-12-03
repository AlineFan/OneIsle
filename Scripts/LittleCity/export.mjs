import {writeFileSync} from 'node:fs';
import {TownBuilder,TerrainBuilder} from '@/scenario/builder.ts';
import {emptyWorld} from '@/world/world.ts';
import {resolveShape} from '@/resolve/index.ts';
import {allGenerators,allParts} from '@/gen/discover.ts';
import {saucerMesh,domeMesh,lightsMesh} from '@/life/mischief/ufo-art.ts';
import {key,CELL_H} from '@/core/grid.ts';
import {MeshBuilder,PATTERN,mergeMeshes} from '@/gen/mesh.ts';
import {smoothBall} from '@/gen/soft.ts';
import {airborne} from '@/gen/airborne.ts';
const out={};
for(const [name,w,d,floors,color] of [['cottage',1,1,1,2],['townhouse',1,1,2,1],['tallhouse',1,1,3,3],['longhouse',2,1,1,3]]) {
 const terrain=new TerrainBuilder(77).rect(4,4,30,30,1).build();
 const b=new TownBuilder(emptyWorld(77),terrain);b.house(10,10,{w,d,floors,color});
 const plan=resolveShape(b.world,terrain),s=plan.structures.get(plan.structureAt.get(key(10,1,10)));
 const m=allGenerators().build(s,plan,allParts()).mesh;
 out[name]=pack(m,10+w/2,CELL_H,10+d/2);
}
{ const terrain=new TerrainBuilder(77).rect(4,4,30,30,1).build();
  const b=new TownBuilder(emptyWorld(77),terrain);
  b.house(10,10,{w:2,d:1,floors:2,color:4});b.house(10,11,{w:1,d:1,floors:1,color:4});
  const plan=resolveShape(b.world,terrain),s=plan.structures.get(plan.structureAt.get(key(10,1,10)));
  out.hall=pack(allGenerators().build(s,plan,allParts()).mesh,11,CELL_H,11);
  // A lower entrance wing creates an L silhouette within the existing 2 × 1 city lot.
  out.hall.position=out.hall.position.map((v,i)=>i%3===2?v*0.5:v);
}
{ const terrain=new TerrainBuilder(77).rect(4,4,30,30,1).build(); const b=new TownBuilder(emptyWorld(77),terrain);b.tower(10,10,{floors:2}); const plan=resolveShape(b.world,terrain),s=plan.structures.get(plan.structureAt.get(key(10,1,10)));out.tower=pack(allGenerators().build(s,plan,allParts()).mesh,10.5,CELL_H,10.5); }
// Upstream lighthouse generator (ringed shaft, gallery and lamp room), five floors tall.
{
 const terrain=new TerrainBuilder(77).rect(4,4,30,30,1).build(),b=new TownBuilder(emptyWorld(77),terrain);
 b.stack('lighthouse',10,10,{floors:5});
 const plan=resolveShape(b.world,terrain),s=plan.structures.get(plan.structureAt.get(key(10,1,10)));
 out.lighthouse=pack(allGenerators().build(s,plan,allParts()).mesh,10.5,CELL_H,10.5);
}
// Upstream barn (rule R-H18): a long one-storey house beside a garden reads as a barn.
{
 const terrain=new TerrainBuilder(77).rect(4,4,34,34,1).build(),b=new TownBuilder(emptyWorld(77),terrain);
 b.house(10,10,{w:4,d:2,color:3});b.garden(15,9,17,12);
 const plan=resolveShape(b.world,terrain),s=plan.structures.get(plan.structureAt.get(key(10,1,10)));
 out.barn=pack(allGenerators().build(s,plan,allParts()).mesh,12,CELL_H,11);
}
{
 const terrain=new TerrainBuilder(77).rect(4,4,30,30,1).build(),b=new TownBuilder(emptyWorld(77),terrain);
 b.stack('windmill',10,10,{floors:2});
 const plan=resolveShape(b.world,terrain),s=plan.structures.get(plan.structureAt.get(key(10,1,10))),parts=allParts();
 const baked={...parts,has:(category,type)=>type==='mill-cap'?false:parts.has(category,type)};
 const body=allGenerators().build(s,plan,baked),hub=Object.values(body.anchors)[0];
 if(!hub)throw new Error('Windmill hub missing');
 const sails=parts.actor({id:5201,type:'windmill-sails',params:{}},{plan}).mesh;
 const p=Array.from(sails.position),n=Array.from(sails.normal);
 for(let i=0;i<p.length;i+=3){const x=p[i],y=p[i+1],z=p[i+2];p[i]=hub[0]*x+hub[4]*y+hub[8]*z+hub[12];p[i+1]=hub[1]*x+hub[5]*y+hub[9]*z+hub[13];p[i+2]=hub[2]*x+hub[6]*y+hub[10]*z+hub[14];const a=n[i],c=n[i+1],d=n[i+2];n[i]=hub[0]*a+hub[4]*c+hub[8]*d;n[i+1]=hub[1]*a+hub[5]*c+hub[9]*d;n[i+2]=hub[2]*a+hub[6]*c+hub[10]*d;}
 out.mill=pack(mergeMeshes([body.mesh,{...sails,position:new Float32Array(p),normal:new Float32Array(n)}]),10.5,CELL_H,10.5);
}
out.saucer=pack(saucerMesh(),0,0,0);out.dome=pack(domeMesh(),0,0,0);out.lights0=pack(lightsMesh(0),0,0,0);out.lights1=pack(lightsMesh(1),0,0,0);
// Only the occupant changes: the original saucer, dome and both light meshes above are untouched.
{
 const b=new MeshBuilder({ink:'onething-cat'});b.setPattern(airborne(PATTERN.none));
 b.setInk('body').setColor('#fff5df');smoothBall(b,0,0.055,0,0.13,0.085,0.1,10,5);
 b.setInk('head').setColor('#fff9ed');smoothBall(b,0,0.21,0.01,0.145,0.115,0.125,12,7);
 for(const side of [-1,1]){
  const a=[side*0.065,0.285,0.075],tip=[side*0.14,0.385,0.01],c=[side*0.148,0.25,0.05],back=[side*0.1,0.28,-0.055];
  b.setInk('ear'+side).setColor('#fff9ed');b.tri(a,c,tip);b.tri(a,tip,c);b.tri(a,tip,back);b.tri(c,back,tip);
  b.setColor('#e8a0a8');b.tri([side*0.087,0.29,0.08],[side*0.13,0.345,0.028],[side*0.13,0.275,0.068]);b.tri([side*0.13,0.275,0.068],[side*0.13,0.345,0.028],[side*0.087,0.29,0.08]);
  b.setInk('eye'+side).setColor('#34313b');smoothBall(b,side*0.057,0.22,0.126,0.019,0.029,0.012,8,4);
  b.setInk('whisker'+side).setColor('#625b60');
  for(const y of [0.165,0.18]) b.box([side>0?0.085:-0.19,y,0.116],[side>0?0.19:-0.085,y+0.006,0.12]);
 }
 b.setInk('nose').setColor('#e68e9b');smoothBall(b,0,0.172,0.14,0.017,0.012,0.01,8,4);
 out.cat=pack(b.build(),0,-0.36,0);
}
function pack(m,x,y,z){
 const p=Array.from(m.position).map((v,i)=>Math.round((v-[x,y,z][i%3])*100000)/100000);
 return {position:p,normal:Array.from(m.normal).map(x=>Math.round(x*1000)/1000),color:Array.from(m.color),pattern:Array.from(m.pattern),ink:Array.from(m.inkId)};
}
writeFileSync(process.argv[2],JSON.stringify(out));
console.log(Object.fromEntries(Object.entries(out).map(([k,v])=>[k,v.position.length/9])));
