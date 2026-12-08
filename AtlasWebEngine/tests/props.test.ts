import {it,expect} from 'vitest';
import type {TownView} from '@/render';
import {buildTown,decorate} from '../src/town';
import {frame,native,type Domain} from '../src/model';
import {allGenerators,allParts} from '@/gen/discover';
import {columnIndex} from '@/core/grid';

it('uses the original fountain, stall, marble and water-only dock without fallback houses',()=>{
 const domain:Domain={id:'props',name:'物品',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]};
 for(const asset of ['fountain','stall','marble','dock']){
  const point=native(asset==='dock'?[43.5,24.5]:[24.5,24.5],frame(domain));
  domain.entities=[{id:asset,type:'achievement',title:asset,asset,point,progress:1,festive:true,rotation:0}];
  const town=buildTown(domain),p=town.placements[0];
  const structures=[...town.shape.structures.values()];
  const structure=structures.find(s=>s.kind===asset)!;
  expect(structure,asset).toBeDefined();expect(structures.some(s=>s.kind==='house')).toBe(false);
  expect(allGenerators().build(structure,town.shape,allParts()).mesh.position.length).toBeGreaterThan(0);
  if(asset==='fountain')expect(town.dressing.actors.some(a=>a.type==='water-jet')).toBe(true);
  if(asset==='dock'){
   expect(town.terrain.height[columnIndex(p.x,p.z)]).toBe(0);
   const expanded=buildTown({...domain,polygons:[[[-600,-600],[700,-600],[700,600],[-600,600]]]});
   const berth=expanded.placements[0];expect(expanded.terrain.height[columnIndex(berth.x,berth.z)]).toBe(0);
  }
  const view={stage:{spawnMesh:()=>({release(){}})}} as unknown as TownView;
  expect(decorate(view,town),asset).toHaveLength(1);
  domain.entities[0].festive=false;
  expect(decorate(view,buildTown(domain)),asset).toHaveLength(0);
  const saved=JSON.stringify(domain);
  expect(buildTown(JSON.parse(saved)).placements[0].entity.id).toBe(asset);
 }
});
