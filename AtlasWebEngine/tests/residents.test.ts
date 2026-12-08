import {it,expect} from 'vitest';
import {buildTown} from '../src/town';
import {frame,native,type Domain,type Entity} from '../src/model';
import {createCrowd} from '@/life/people/crowd';
import {clock,watch} from '@/life/people/testing';
import {columnIndex} from '@/core/grid';

const domain:Domain={id:'island',name:'领域',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]};
function object(id:string,asset:string,x=22,z=23):Entity {
 return {id,type:'achievement',title:id,asset,point:native([x+.2,z+.2],frame(domain)),progress:1,festive:false,rotation:0};
}
it('keeps empty islands, the origin, trees and goal towers unpopulated',()=>{
 for(const entities of [[],[object('tree','pineTree')],[object('goal','clock-tower')]]){
  expect(buildTown({...domain,entities}).dressing.actors.filter(a=>a.type==='resident')).toHaveLength(0);
 }
 expect(buildTown({...domain,id:'__origin',entities:[object('house','cottage')]}).dressing.actors).toHaveLength(0);
});
it('populates placed homes, preserves the census on reload, and removes it with the houses',()=>{
 const world={...domain,entities:[object('home','cottage'),object('hall','academyHall',28,23)]};
 const town=buildTown(world),residents=town.dressing.actors.filter(a=>a.type==='resident');
 expect(residents.length).toBeGreaterThan(0);
 expect(residents.some(a=>a.variant!=='indoors')).toBe(true);
 expect(town.dressing.actors.some(a=>a.type==='door-leaf')).toBe(true);
 expect(town.dressing.props).toHaveLength(0);
 expect(buildTown(JSON.parse(JSON.stringify(world))).dressing.actors.filter(a=>a.type==='resident')).toEqual(residents);
 const empty=buildTown(domain);
 const time=clock(107),crowd=createCrowd();crowd.sync(town.shape,town.dressing,time.time);
 expect(crowd.people.length).toBe(residents.length);
 crowd.sync(empty.shape,empty.dressing,time.time);
 for(let i=0;i<120*30;i++)crowd.step(time.tick(1/30),time.time);
 expect(crowd.people.filter(p=>p.mode!=='gone')).toHaveLength(0);
});
it('lets residents move on island land without crossing water or terrain steps',()=>{
 const town=buildTown({...domain,entities:[object('home','cottage'),object('hall','academyHall',28,23),object('garden','grass',24,23)]});
 const time=clock(107),crowd=createCrowd();crowd.sync(town.shape,town.dressing,time.time);
 const monitor=watch(crowd);
 for(let i=0;i<180*30;i++){
  crowd.step(time.tick(1/30),time.time);monitor.check();
  for(const p of crowd.people.filter(p=>p.visible))expect(town.terrain.height[columnIndex(Math.floor(p.x),Math.floor(p.z))]).toBeGreaterThan(0);
 }
 expect(monitor.mostOut).toBeGreaterThan(0);expect(monitor.moving).toBeGreaterThan(0);
 expect(monitor.problems).toEqual([]);
});
it('shows activity at a lone home without adding roads, and lets residents return home at night',()=>{
 const town=buildTown({...domain,entities:[object('home','cottage')]});
 const time=clock(107),crowd=createCrowd();crowd.sync(town.shape,town.dressing,time.time);
 const monitor=watch(crowd);
 for(let i=0;i<180*30;i++){crowd.step(time.tick(1/30),time.time);monitor.check();}
 expect(monitor.mostOut).toBeGreaterThan(0);expect(monitor.moving).toBeGreaterThan(0);
 expect(monitor.problems).toEqual([]);expect(town.shape.world.floors.size).toBe(0);
 time.hold('night');
 for(let i=0;i<120*30;i++)crowd.step(time.tick(1/30),time.time);
 expect(crowd.people.every(p=>p.mode==='home')).toBe(true);
});
