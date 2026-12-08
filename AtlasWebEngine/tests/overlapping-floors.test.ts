import {it,expect} from 'vitest';
import {buildTown} from '../src/town';
import {frame,native,type Domain,type Entity} from '../src/model';
const domain:Domain={id:'domain',name:'领域',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]};
function entity(id:string,asset:string,x:number,z:number):Entity {
 return {id,type:asset==='clock-tower'?'milestone':'achievement',title:id,asset,point:native([x+.2,z+.2],frame(domain)),progress:0,festive:false,rotation:0};
}
it('rebuilds adjacent goals sharing a plaza without losing either goal',()=>{
 const entities=[entity('first','clock-tower',10,10),entity('second','clock-tower',10,12)];
 const snapshot=JSON.stringify(entities),town=buildTown({...domain,entities});
 expect(town.placements.map(p=>p.entity.id)).toEqual(['first','second']);
 expect([...town.shape.roles.values()].filter(r=>r.role==='clock-tower')).toHaveLength(2);
 expect(JSON.stringify(entities)).toBe(snapshot);
 expect(buildTown({...domain,entities}).shape.world.floors).toEqual(town.shape.world.floors);
 expect(buildTown({...domain,entities:entities.slice(1)}).placements.map(p=>p.entity.id)).toEqual(['second']);
});
it('rebuilds overlapping ground-cover and road tiles idempotently',()=>{
 for(const asset of ['grass','daisy','poppy','lavender','road']){
  const entities=[entity('a',asset,10,10),entity('b',asset,10,11)];
  if(asset==='road')entities[1].point=entities[0].point;
  expect(buildTown({...domain,entities}).placements).toHaveLength(2);
 }
});
