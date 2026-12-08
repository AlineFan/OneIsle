import {it,expect} from 'vitest';
import {frameOf,project,rayAt,type CameraPose} from '@/render/camera';
import {islandCamera,globalPoint} from '../src/spatial';
import {frame,native,type Domain} from '../src/model';
import {buildTown} from '../src/town';
import {navigationMask} from '../src/navigation';
const a:Domain={id:'a',name:'a',seed:107,green:1,growth:[],polygons:[[[-200,-120],[200,-120],[200,120],[-200,120]]],entities:[]};
it('aligns a tiny origin and large far-away domains at overview and 23.3x zoom',()=>{
 for(const unit of [1,12,40])for(const zoom of [.08,3,23.3])for(const yaw of [0,35,120]) {
  const f={x:700,z:2000,unit},pose:CameraPose={yaw,pitch:50,zoom,target:[60,0,170]},local:[number,number,number]=[19.5,2.4,25.5];
  const p=native([local[0],local[2]],f),g=project(frameOf(pose,1100,760),globalPoint(p,local[1],f),1100,760);
  const lf=frameOf(islandCamera(pose,f),1100,760),s=project(lf,local,1100,760);
  expect(s[0]).toBeCloseTo(g[0],7);expect(s[1]).toBeCloseTo(g[1],7);
  const ray=rayAt(lf,...s,1100,760),t=(local[1]-ray.origin[1])/ray.dir[1];
  expect(ray.origin[0]+t*ray.dir[0]).toBeCloseTo(local[0],7);
 }
});
it('starts empty and adds exactly the saved objects without auto street props',()=>{
 const bare=buildTown(a);expect(bare.placements).toHaveLength(0);expect(bare.shape.structures.size).toBe(0);expect(bare.dressing.props).toHaveLength(0);
 const withGoal=buildTown({...a,entities:[{id:'g',type:'milestone',title:'goal',asset:'clock-tower',point:[0,0],progress:0,festive:false,rotation:0}]});
 expect(withGoal.placements.map(p=>p.entity.id)).toEqual(['g']);expect(withGoal.dressing.props).toHaveLength(0);
 expect(withGoal.dressing.actors.every(x=>['door-leaf','windmill-sails','mill-cap','window-light','lighthouse-beam','sailboat','fishing-boat','rowboat','ship-call'].includes(x.type))).toBe(true);
});
it('includes neighbouring offscreen land in the navigation mask without drawing it twice',()=>{
 const b={...a,id:'b',polygons:a.polygons.map(poly=>poly.map(([x,z])=>[x+410,z] as [number,number]))};
 const mask=navigationMask(a,[a,b]),f=frame(a);expect(mask.some(Boolean)).toBe(true);
 for(let z=0;z<48;z++)for(let x=0;x<48;x++){const p=native([x+.5,z+.5],f);if(p[0]>210&&Math.abs(p[1])<120)expect(mask[z*48+x]).toBe(1);}
 expect(buildTown(a,[a,b]).terrain.height).toEqual(buildTown(a).terrain.height);
});

import {createLife} from '@/life/runtime';
import {createSignals} from '@/life/signals';
import {recordingStage} from '@/life/testing/stage';
import sailboat from '@/life/boats/sailboat.behaviour';
import fishing from '@/life/boats/fishing-boat.behaviour';
import rowboat from '@/life/boats/rowboat.behaviour';
import harbour from '@/life/ships/harbour.system';
import ferry from '@/life/ships/ferry.system';
import {harbourOf} from '@/life/ships/visit';
import {hullClear,obstacleColumns,seaField} from '@/rules/life/ship-routes';
import {hullSize} from '@/rules/life/berths.fact';
import {contains} from '../src/model';
it('keeps moving boats off both islands throughout a ten-minute voyage',()=>{
 const b={...a,id:'b',polygons:a.polygons.map(poly=>poly.map(([x,z])=>[x+450,z+90] as [number,number]))};
 const town=buildTown(a,[a,b]),rec=recordingStage(town),signals=createSignals(107);
 signals.hold('day');
 const life=createLife(rec.stage,signals,{behaviours:[sailboat,fishing,rowboat],systems:[harbour,ferry]});life.sync(town);
 let samples=0,largeSamples=0;const field=seaField(obstacleColumns(town.terrain,town.shape.facts.kinds));
 for(let tick=0;tick<12000;tick++){
  life.update(signals.advance(.05));
  const points:[number,number][]=[];
  for(const actor of town.dressing.actors.filter(x=>['sailboat','fishing-boat','rowboat'].includes(x.type))){const r=rec.of(actor.id);if(r.visible&&r.moves)points.push([r.matrix[12],r.matrix[14]]);}
  for(const ship of harbourOf(rec.stage)?.ships??[])if(ship.body){largeSamples++;points.push([ship.pose.x,ship.pose.z]);expect(hullClear(field,hullSize(ship.kind as 'galleon'),ship.pose.x,ship.pose.z,ship.pose.yaw,0)).toBe(true);}
  for(const ship of harbourOf(rec.stage)?.passers??[])if(ship.body && ship.phase==='crossing'){
    largeSamples++;
    const yaw=Math.atan2(ship.to[0]-ship.from[0],ship.to[1]-ship.from[1]),h=hullSize('galleon');
    for(let along=h.stern;along<=h.bow;along+=.5)for(const side of [-h.halfBeam,0,h.halfBeam])points.push([ship.m[12]+Math.sin(yaw)*along+Math.cos(yaw)*side,ship.m[14]+Math.cos(yaw)*along-Math.sin(yaw)*side]);
  }
  for(const p of points){const n=native(p,town.frame);expect(contains(n,a.polygons)).toBe(false);expect(contains(n,b.polygons)).toBe(false);samples++;}
 }
 life.dispose();expect(samples).toBeGreaterThan(100);expect(largeSamples).toBeGreaterThan(100);
},30000);
