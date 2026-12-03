import {terraceTops} from '@/gen/terrain/terrain.gen';
import {navigationMask} from './navigation';
import { TownBuilder } from '@/scenario';
import { emptyWorld } from '@/world/world';
import { columnIndex,key } from '@/core/grid';
import { resolveShape,resolveDressing } from '@/resolve/index';
import { type Domain,local,terrain } from './model';
import { allParts } from '@/gen/discover';
import { translation } from '@/core/mat4';
import type { TownView } from '@/render';

export function buildTown(d:Domain,domains:Domain[]=[d]) {
  const built=terrain(d),t=built.terrain,b=new TownBuilder(emptyWorld(d.seed),t);
  const placements: {entity:Domain['entities'][number];x:number;z:number;y:number}[]=[];
  for(const e of d.entities){
    const [u,v]=local(e.point,built.frame),x=Math.max(2,Math.min(41,Math.floor(u))),z=Math.max(2,Math.min(41,Math.floor(v)));
    // Make a level pad under an existing saved building. Never mutate its native coordinate.
    const h=Math.max(1,t.height[columnIndex(x,z)]);
    const turned=e.rotation%2!==0;
    const w=e.asset==='barn'?6:3,depth=e.asset==='barn'?6:3;
    for(let dz=0;dz<depth;dz++)for(let dx=0;dx<w;dx++)t.height[columnIndex(x+dx,z+dz)]=h;
    if(e.asset==='origin'){}
    else if(e.asset==='road')b.path(x,z);
    else if(e.asset==='pineTree'||e.asset==='oakTree'||e.asset==='birch'||e.asset==='blossom'||e.asset==='orchard')b.put('tree',x,z);
    else if(['grass','daisy','poppy','lavender'].includes(e.asset))b.garden(x,z,x+1,z+1);
    else if(e.asset==='lighthouse')b.stack('lighthouse',x,z,{floors:5});
    else if(e.asset==='mill')b.stack('windmill',x,z,{floors:2});
    else if(e.asset==='clock-tower'){
      for(let dz=0;dz<3;dz++)for(let dx=0;dx<4;dx++)t.height[columnIndex(x+dx,z+dz)]=h;
      b.plaza(x+1,z,x+3,z+2);b.tower(x,z,{floors:5});
    }
    else if(e.asset==='watchtower')b.tower(x,z,{floors:3});
    else if(e.asset==='barn'){b.house(x,z,{w:turned?2:4,d:turned?4:2,color:3});b.garden(x+4,z,x+5,z+2);}
    else b.house(x,z,{w:turned?1:(e.asset==='academyHall'?3:2),d:turned?(e.asset==='academyHall'?3:2):1,floors:e.asset==='academyHall'?2:1,color:2});
    placements.push({entity:e,x,z,y:h});
  }
  Object.assign(t,{atlasBlocked:navigationMask(d,domains)});
  const shape=resolveShape(b.world,t),dressing=resolveDressing(shape);
  // The atlas contains user-owned objects, not the demo town's automatic street dressing.
  dressing.props=[];
  dressing.actors=d.id==='__origin'?[]:dressing.actors.filter(a=>['windmill-sails','mill-cap','window-light','lighthouse-beam','sailboat','fishing-boat','rowboat','ship-call'].includes(a.type));
  const atlasRoofs:Record<string,string>={};
  for(const p of placements){const id=shape.structureAt.get(key(p.x,p.y,p.z));if(id!==undefined&&p.entity.roof!==undefined)atlasRoofs[String(id)]='#'+p.entity.roof.toString(16).padStart(6,'0');}
  Object.assign(shape.world,{atlasRoofs});
  const tops=terraceTops(Array.from({length:48*48},(_,i)=>i),shape);
  return {...built,shape,dressing,placements,tops};
}
// Original upstream props, not re-drawn decorations. Kept outside the seasonal snow rules.
export function decorate(view:TownView,town:ReturnType<typeof buildTown>,night:boolean) {
  const handles:ReturnType<TownView['stage']['spawn']>[]=[];
  const parts=allParts();
  for(const p of town.placements.filter(p=>p.entity.type==='origin')){
    const mesh=parts.prop({id:'journey-origin',type:'flag',variant:'pole',params:{}} as never,{plan:town.shape}).mesh;
    handles.push(view.stage.spawnMesh(mesh,translation(p.x+.5,p.y*.8,p.z+.5)));
  }
  for(const p of town.placements.filter(p=>p.entity.festive)){
    const base={id:`atlas-${p.entity.id}`,params:{}};
    for(const [type,x,y,z,span] of [[night?'festival-lights':'bunting',p.x-1,p.y*.8+2.8,p.z,5],['wreath',p.x+.5,p.y*.8+1,p.z+1.03,0]] as const){
      if(!parts.has('prop',type))continue;
      const mesh=parts.prop({...base,type} as never,{plan:town.shape,span}).mesh;
      handles.push(view.stage.spawnMesh(mesh,translation(x,y,z)));
    }
  }
  return handles;
}
