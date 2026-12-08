import {it,expect} from 'vitest';
import type {TownView} from '@/render';
import type {MeshData} from '@/gen/mesh';
import {buildTown,decorate} from '../src/town';
import {frame,native,type Domain} from '../src/model';
import {allGenerators,allParts} from '@/gen/discover';
import {Triangle,Vector3} from 'three';
import {PATTERN} from '@/gen/mesh';
import {ornamentLoops} from '../src/ornaments';

it('renders each celebration as original props, with no fallback house, without unrelated decorations',()=>{
 const domain:Domain={id:'test',name:'庆典',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]};
 for(const [asset,count] of [['festivalTree',1],['celebrationFlags',3],['festivalLights',3]] as const){
  domain.entities=[{id:asset,title:asset,type:'achievement',asset,point:native([24.2,24.2],frame(domain)),progress:0,festive:true,rotation:1}];
  const town=buildTown(domain),saved=JSON.stringify(domain);
  expect(town.shape.world.blocks.size).toBe(0);
  {
   const meshes:MeshData[]=[],transforms:number[][]=[];
   const view={stage:{spawnMesh:(mesh:MeshData,transform:number[])=>{meshes.push(mesh);transforms.push(transform);return {release(){}};}}} as unknown as TownView;
   const handles=decorate(view,town);
   expect(handles).toHaveLength(count);
   expect(meshes.every(mesh=>mesh.position.length>50&&[...mesh.position].every(Number.isFinite))).toBe(true);
   expect(transforms.every(m=>m.length===16&&m.every(Number.isFinite))).toBe(true);
   // The two standalone decorations must read differently, including their supports.
   const patterns=meshes.flatMap(mesh=>Array.from(mesh.pattern));
   if(asset==='celebrationFlags'){
    expect(patterns).toContain(PATTERN.cloth);
    expect(patterns).not.toContain(PATTERN.glow);
   }else if(asset==='festivalLights'){
    expect(patterns).toContain(PATTERN.glow);
    expect(patterns).not.toContain(PATTERN.cloth);
   }
   // Quarter-turn rotation is applied to the whole decoration, including its supports.
   expect(transforms[0][0]).toBeCloseTo(0);expect(transforms[0][2]).toBeCloseTo(-1);
  }
  expect(JSON.stringify(domain)).toBe(saved);
  expect(buildTown({...domain,entities:[]}).placements).toHaveLength(0);
 }
});

it('attaches manual reward ornaments to the real canopy or roof, never a floating span',()=>{
 const domain:Domain={id:'manual',name:'成绩',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]};
 for(const asset of ['pineTree','oakTree','cottage','academyHall','barn','watchtower','lighthouse','grass','daisy','mill','road']){
  domain.entities=[{id:asset,title:asset,type:'achievement',asset,point:[0,0],progress:1,festive:true,rotation:1}];
  const town=buildTown(domain),meshes:MeshData[]=[];
  const view={stage:{spawnMesh:(mesh:MeshData)=>{meshes.push(mesh);return {release(){}};}}} as unknown as TownView;
  expect(decorate(view,town),asset).toHaveLength(1);
  expect(meshes[0].pattern).toContain(PATTERN.glow);
  expect(meshes[0].pattern).toContain(PATTERN.none);
  expect(meshes[0].pattern).not.toContain(PATTERN.cloth);
  if(['pineTree','oakTree','cottage','academyHall'].includes(asset)){
   const structure=[...town.shape.structures.values()].find(s=>s.kind==='tree'||s.kind==='house')!;
   const mesh=allGenerators().build(structure,town.shape,allParts()).mesh;
   const loops=ornamentLoops(mesh,structure.kind==='tree');
   expect(loops.length,asset).toBeGreaterThan(0);
   const triangles:Triangle[]=[];
   for(let i=0;i<mesh.position.length;i+=9)triangles.push(new Triangle(new Vector3().fromArray(mesh.position,i),new Vector3().fromArray(mesh.position,i+3),new Vector3().fromArray(mesh.position,i+6)));
   for(const point of loops.flat()){
    const p=new Vector3(...point),closest=new Vector3();
    expect(Math.min(...triangles.map(t=>t.closestPointToPoint(p,closest).distanceTo(p))),asset).toBeLessThan(.0001);
   }
  }
  domain.entities[0].festive=false;
  expect(decorate(view,buildTown(domain)),asset).toHaveLength(0);
 }
});

it('keeps every focus plant free of ornaments across seeds and rotations',()=>{
 for(const seed of [107,223,339])for(const asset of ['pineTree','oakTree','birch','blossom','grass','daisy','poppy','lavender']){
  const domain:Domain={id:'focus',name:'专注',seed,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[{id:asset,title:asset,type:'achievement',asset,point:[0,0],progress:1,festive:false,rotation:seed%4}]};
  const spawnMesh=()=>{throw Error('Focus plants must never spawn ornaments');};
  const view={stage:{spawnMesh}} as unknown as TownView;
  const town=buildTown(domain);
  expect(decorate(view,town),`${seed}:${asset}`).toHaveLength(0);
  expect(town.dressing.props).toHaveLength(0);
 }
});
