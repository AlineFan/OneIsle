// Add the four original Little City prop meshes to the native fallback catalog.
import {readFileSync,writeFileSync} from 'node:fs';
import {TownBuilder,TerrainBuilder} from '@/scenario/builder.ts';
import {emptyWorld} from '@/world/world.ts';
import {resolveShape} from '@/resolve/index.ts';
import {allGenerators,allParts} from '@/gen/discover.ts';
import {key,CELL_H} from '@/core/grid.ts';
const path=process.argv[2],catalog=JSON.parse(readFileSync(path,'utf8'));
for(const kind of ['fountain','stall','dock','marble']){
 const terrain=new TerrainBuilder(77).flat().build();
 const y=kind==='dock'?0:1;
 if(kind==='dock')terrain.height[20*48+20]=0;
 const b=new TownBuilder(emptyWorld(77),terrain);b.block(kind,20,y,20);
 const plan=resolveShape(b.world,terrain),structure=plan.structures.get(plan.structureAt.get(key(20,y,20)));
 const mesh=allGenerators().build(structure,plan,allParts()).mesh;
 catalog[kind]={position:Array.from(mesh.position).map((v,i)=>Math.round((v-[20.5,y*CELL_H,20.5][i%3])*100000)/100000),normal:Array.from(mesh.normal),color:Array.from(mesh.color),pattern:Array.from(mesh.pattern),ink:Array.from(mesh.inkId)};
 console.log(kind,mesh.position.length/9,'triangles');
}
writeFileSync(path,JSON.stringify(catalog));
