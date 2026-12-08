import {it,expect} from 'vitest';
import {buildTown} from '../src/town';
import {allGenerators,allParts} from '@/gen/discover';
import {PATTERN} from '@/gen/mesh';
import {FLOOR} from '@/style/ground';
import {frame,native,type Domain,type Entity} from '../src/model';
const domain:Domain={id:'turf',name:'草皮',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]};
const object=(asset:string,x=24):Entity=>({id:asset,type:'achievement',title:asset,asset,point:native([x+.2,24.2],frame(domain)),progress:1,festive:false,rotation:0});
it('renders grass as only a low green surface, while flower items retain planting',()=>{
 for(const asset of ['grass','daisy','poppy','lavender']){
  const town=buildTown({...domain,entities:[object(asset)]});
  const garden=[...town.shape.structures.values()].find(s=>s.kind==='garden')!;
  const mesh=allGenerators().build(garden,town.shape,allParts()).mesh;
  expect(mesh.position.length).toBeGreaterThan(0);
  const top=town.placements[0].y*.8+FLOOR.gardenLift;
  const highest=Math.max(...Array.from(mesh.position).filter((_,i)=>i%3===1));
  if(asset==='grass'){
   expect(highest).toBeLessThanOrEqual(top+.0001);
   expect(new Set(mesh.pattern)).toEqual(new Set([PATTERN.none]));
  }else expect(highest).toBeGreaterThan(top+.05);
 }
});
it('keeps adjacent grass bare when joined to a flower region and survives reload/deletion',()=>{
 const saved={...domain,entities:[object('grass'),object('daisy',26)]};
 const town=buildTown(JSON.parse(JSON.stringify(saved)));
 const garden=[...town.shape.structures.values()].find(s=>s.kind==='garden')!;
 const mesh=allGenerators().build(garden,town.shape,allParts()).mesh;
 const top=town.placements[0].y*.8+FLOOR.gardenLift;
 for(let i=0;i<mesh.position.length;i+=3)if(mesh.position[i]>24.1&&mesh.position[i]<25.9&&mesh.position[i+2]>24.1&&mesh.position[i+2]<25.9)expect(mesh.position[i+1]).toBeLessThanOrEqual(top+.0001);
 expect(buildTown({...saved,entities:[object('grass')]}).placements.map(p=>p.entity.id)).toEqual(['grass']);
 expect(buildTown({...saved,entities:[]}).shape.world.floors.size).toBe(0);
});
it('invalidates the rendered garden when a flower is changed to grass at the same position',()=>{
 const garden=(asset:string)=>[...buildTown({...domain,entities:[object(asset)]}).shape.structures.values()].find(s=>s.kind==='garden')!;
 expect(garden('grass').hash).not.toBe(garden('daisy').hash);
 expect(garden('grass').hash).toBe(garden('grass').hash);
});
it('uses the selected original tree species and invalidates meshes on a species edit',()=>{
 for(const seed of [71,107,223]){
  const hashes=new Set<number>();
  for(const [asset,role] of Object.entries({pineTree:'pine',oakTree:'round-tree',birch:'cypress',blossom:'fruit-tree'})){
   const town=buildTown({...domain,seed,entities:[object(asset)]});
   const tree=[...town.shape.structures.values()].find(s=>s.kind==='tree')!;
   expect(town.shape.roles.get(tree.id)?.role).toBe(role);hashes.add(tree.hash);
   expect(allGenerators().build(tree,town.shape,allParts()).mesh.position.length).toBeGreaterThan(0);
  }
  expect(hashes.size).toBe(4);
 }
});
it('keeps each flower choice visually distinct using the original garden generator',()=>{
 const signatures=new Set<string>(),hashes=new Set<number>();
 for(const asset of ['daisy','poppy','lavender']){
  const town=buildTown({...domain,entities:[object(asset)]}),s=[...town.shape.structures.values()].find(s=>s.kind==='garden')!;
  expect(town.shape.roles.get(s.id)?.role).toBe('flower-garden');
  const mesh=allGenerators().build(s,town.shape,allParts()).mesh;
  signatures.add(JSON.stringify(Array.from(mesh.color)));hashes.add(s.hash);
 }
 expect(signatures.size).toBe(3);expect(hashes.size).toBe(3);
});
