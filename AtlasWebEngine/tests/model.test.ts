import {describe,it,expect} from 'vitest';
import {frame,local,native,terrain,decodeWorld,type Domain} from '../src/model';
import {buildTown,decorate} from '../src/town';
const domain:Domain={id:'a',name:'领域',seed:123,green:0,growth:[],polygons:[[[-150,-150],[150,-150],[150,150],[-150,150]]],entities:[]};
describe('Swift world adapter',()=>{
  it('round-trips native coordinates at any island scale',()=>{const f=frame(domain);for(const p of [[0,0],[-120,40],[100,100]] as [number,number][]){const r=native(local(p,f),f);expect(r[0]).toBeCloseTo(p[0],10);expect(r[1]).toBeCloseTo(p[1],10);}});
  it('keeps barren land empty, then grows grass locally and finally fully',()=>{const bare=terrain(domain),partial=terrain({...domain,green:.06,growth:[[0,0]]}),full=terrain({...domain,green:1});expect(bare.green).toBe(0);expect(partial.green).toBeGreaterThan(0);expect(partial.green).toBeLessThan(.5);expect(full.green).toBe(1);expect([...partial.terrain.height]).toEqual([...bare.terrain.height]);});
  it('adding another domain preserves existing geometry',()=>{const first=terrain(domain);decodeWorld({version:1,active:'a',theme:'day',domains:[domain,{...domain,id:'b',polygons:domain.polygons.map(p=>p.map(([x,y])=>[x+1000,y]))}]});expect(terrain(domain)).toEqual(first);});
  it('rejects duplicate IDs and malformed positions',()=>{const w={version:1,active:'a',theme:'day',domains:[domain]};expect(()=>decodeWorld(w)).not.toThrow();expect(()=>decodeWorld({...w,domains:[domain,domain]})).toThrow();expect(()=>decodeWorld({...w,domains:[{...domain,polygons:[[[NaN,0],[0,1],[1,1]]]}]})).toThrow();});
  it('resolves actual upstream clock-tower and barn roles',()=>{const town=buildTown({...domain,green:1,entities:[{id:'goal',type:'milestone',title:'goal',asset:'clock-tower',point:[-70,-40],progress:1,festive:true,rotation:0},{id:'barn',type:'achievement',title:'barn',asset:'barn',point:[70,40],progress:1,festive:true,rotation:0}]});expect(town.placements.map(p=>p.entity.id)).toEqual(['goal','barn']);const roles=[...town.shape.roles.values()].map(r=>r.role);expect(roles).toContain('clock-tower');expect(roles).toContain('barn');});
  it('keeps focus-earned objects free of automatic decorations',()=>{
    const meshes:any[]=[],view={stage:{spawnMesh:(mesh:any)=>{meshes.push(mesh);return {release(){}};}}};
    for(const asset of ['pineTree','oakTree','birch','blossom','grass','daisy','poppy','lavender','cottage','academyHall','barn','watchtower','clock-tower','lighthouse','mill']){
      const town=buildTown({...domain,green:1,entities:[{id:'saved',type:'achievement',title:'已有成绩',asset,point:[0,0],progress:1,festive:false,rotation:0}]});
      expect(decorate(view as never,town),asset).toHaveLength(0);
      expect(town.placements[0].entity.id).toBe('saved');
    }
    expect(meshes).toHaveLength(0);
  });

});
