import {terraceTops} from '@/gen/terrain/terrain.gen';
import {navigationMask} from './navigation';
import { TownBuilder } from '@/scenario';
import { emptyWorld } from '@/world/world';
import { columnIndex,key } from '@/core/grid';
import { resolveShape,resolveDressing } from '@/resolve/index';
import { type Domain,local,terrain } from './model';
import { allGenerators,allParts } from '@/gen/discover';
import { compose,identity,rotationY,translation } from '@/core/mat4';
import type { TownView } from '@/render';
import {groundOrnamentLoop,ornamentLoops,ornamentMesh} from './ornaments';
import {PROP} from '@/style/dressing';

const celebrationAssets=['festivalTree','celebrationFlags','festivalLights'];

export function buildTown(d:Domain,domains:Domain[]=[d]) {
  const built=terrain(d),t=built.terrain,b=new TownBuilder(emptyWorld(d.seed),t);
  // Recipes may share ground tiles. TownBuilder rejects a repeated floor as an
  // invalid player edit, but replaying saved atlas objects must be idempotent.
  function floor(kind:Parameters<TownBuilder['floor']>[0],x0:number,z0:number,x1=x0,z1=z0){
    for(let z=z0;z<=z1;z++)for(let x=x0;x<=x1;x++){
      if(b.world.floors.get(key(x,b.floorLevel(x,z),z))!==kind)b.floor(kind,x,z);
    }
  }
  const placements: {entity:Domain['entities'][number];x:number;z:number;y:number}[]=[];
  for(const e of d.entities){
    const [u,v]=local(e.point,built.frame),x=Math.max(e.asset==='dock'?1:2,Math.min(e.asset==='dock'?46:41,Math.floor(u))),z=Math.max(e.asset==='dock'?1:2,Math.min(e.asset==='dock'?46:41,Math.floor(v)));
    // Make a level pad under an existing saved building. Never mutate its native coordinate.
    const h=e.asset==='dock'?0:Math.max(1,t.height[columnIndex(x,z)]);
    const turned=e.rotation%2!==0;
    const w=e.asset==='barn'?6:3,depth=e.asset==='barn'?6:3;
    const padOffset=celebrationAssets.includes(e.asset)?-1:0;
    if(e.asset!=='dock')for(let dz=0;dz<depth;dz++)for(let dx=0;dx<w;dx++)t.height[columnIndex(x+dx+padOffset,z+dz+padOffset)]=h;
    if(e.asset==='origin'||celebrationAssets.includes(e.asset)){}
    else if(e.asset==='dock'){t.height[columnIndex(x,z)]=0;b.block('dock',x,0,z);}
    else if(e.asset==='fountain'||e.asset==='stall'||e.asset==='marble')b.put(e.asset,x,z);
    else if(e.asset==='road')floor('path',x,z);
    else if(e.asset==='pineTree'||e.asset==='oakTree'||e.asset==='birch'||e.asset==='blossom'||e.asset==='orchard')b.put('tree',x,z);
    else if(['grass','daisy','poppy','lavender'].includes(e.asset))floor('garden',x,z,x+1,z+1);
    else if(e.asset==='lighthouse')b.stack('lighthouse',x,z,{floors:5});
    else if(e.asset==='mill')b.stack('windmill',x,z,{floors:2});
    else if(e.asset==='clock-tower'){
      for(let dz=0;dz<3;dz++)for(let dx=0;dx<4;dx++)t.height[columnIndex(x+dx,z+dz)]=h;
      floor('plaza',x+1,z,x+3,z+2);b.tower(x,z,{floors:5});
    }
    else if(e.asset==='watchtower')b.tower(x,z,{floors:3});
    else if(e.asset==='barn'){b.house(x,z,{w:turned?2:4,d:turned?4:2,color:3});floor('garden',x+4,z,x+5,z+2);}
    else b.house(x,z,{w:turned?1:(e.asset==='academyHall'?3:2),d:turned?(e.asset==='academyHall'?3:2):1,floors:e.asset==='academyHall'?2:1,color:2});
    placements.push({entity:e,x,z,y:h});
  }
  // Preserve saved docks when their domain later expands around the berth.
  for(const p of placements)if(p.entity.asset==='dock')t.height[columnIndex(p.x,p.z)]=0;
  // Grass and flowers share garden floor regions, but only explicit flowers
  // should receive planting. Keep the distinction per cell when regions merge.
  const atlasTurf=new Set<number>();
  for(const p of placements.filter(p=>p.entity.asset==='grass'))for(let dz=0;dz<2;dz++)for(let dx=0;dx<2;dx++)atlasTurf.add(key(p.x+dx,p.y,p.z+dz));
  for(const p of placements.filter(p=>['daisy','poppy','lavender'].includes(p.entity.asset)))for(let dz=0;dz<2;dz++)for(let dx=0;dx<2;dx++)atlasTurf.delete(key(p.x+dx,p.y,p.z+dz));
  const atlasFlowers=new Map<number,string>();
  const flowerColors:Record<string,string>={daisy:'#fdfaf3',poppy:'#e56b58',lavender:'#c6b2ff'};
  for(const p of placements)if(flowerColors[p.entity.asset])for(let dz=0;dz<2;dz++)for(let dx=0;dx<2;dx++)atlasFlowers.set(key(p.x+dx,p.y,p.z+dz),flowerColors[p.entity.asset]);
  Object.assign(b.world,{atlasTurf,atlasFlowers});
  Object.assign(t,{atlasBlocked:navigationMask(d,domains)});
  const shape=resolveShape(b.world,t);
  // Explicit plant choices use the upstream species, rather than terrain-selected random trees.
  const treeRoles={pineTree:'pine',oakTree:'round-tree',birch:'cypress',blossom:'fruit-tree'} as const;
  const roles=new Map(shape.roles);
  for(const p of placements){
    const role=treeRoles[p.entity.asset as keyof typeof treeRoles] ?? (flowerColors[p.entity.asset]?'flower-garden':undefined),id=shape.structureAt.get(key(p.x,p.y,p.z));
    if(role && id!==undefined){roles.set(id,{role,rule:'atlas-plant-choice'});const s=shape.structures.get(id)!;for(const c of role)s.hash=(Math.imul(s.hash,31)^c.charCodeAt(0))>>>0;}
  }
  const plantedShape={...shape,roles},dressing=resolveDressing(plantedShape);
  // The upstream hash memo knows floors, but not our per-cell turf choice.
  // Include it after resolution so changing flowers to turf redraws the mesh.
  for(const s of shape.structures.values())if(s.kind==='garden')for(const cell of s.cells)if(atlasTurf.has(cell))s.hash=(Math.imul(s.hash,31)^cell^0x74757266)>>>0;
  for(const s of shape.structures.values())if(s.kind==='garden')for(const cell of s.cells)for(const c of atlasFlowers.get(cell)??'')s.hash=(Math.imul(s.hash,31)^c.charCodeAt(0))>>>0;
  // Keep user-owned buildings and their residents, without automatic street clutter.
  dressing.props=[];
  dressing.actors=d.id==='__origin'?[]:dressing.actors.filter(a=>['water-jet','resident','door-leaf','windmill-sails','mill-cap','window-light','lighthouse-beam','sailboat','fishing-boat','rowboat','ship-call'].includes(a.type));
  const atlasRoofs:Record<string,string>={};
  for(const p of placements){const id=shape.structureAt.get(key(p.x,p.y,p.z));if(id!==undefined&&p.entity.roof!==undefined)atlasRoofs[String(id)]='#'+p.entity.roof.toString(16).padStart(6,'0');}
  Object.assign(shape.world,{atlasRoofs});
  const tops=terraceTops(Array.from({length:48*48},(_,i)=>i),shape);
  return {...built,shape:plantedShape,dressing,placements,tops};
}
// Original upstream props, not re-drawn decorations. Kept outside the seasonal snow rules.
export function decorate(view:TownView,town:ReturnType<typeof buildTown>) {
  const handles:ReturnType<TownView['stage']['spawn']>[]=[];
  const parts=allParts();
  for(const p of town.placements.filter(p=>p.entity.type==='origin')){
    const mesh=parts.prop({id:'journey-origin',type:'flag',variant:'pole',params:{}} as never,{plan:town.shape}).mesh;
    handles.push(view.stage.spawnMesh(mesh,translation(p.x+.5,p.y*.8,p.z+.5)));
  }
  for(const p of town.placements.filter(p=>celebrationAssets.includes(p.entity.asset))){
    const transform=compose(translation(p.x+.5,p.y*.8,p.z+.5),rotationY(p.entity.rotation*Math.PI/2));
    const spawn=(type:string,x:number,y:number,z:number,span=0,variant?:string)=>{
      const mesh=parts.prop({id:`atlas-${p.entity.id}-${type}-${x}`,type,variant,params:{}} as never,{plan:town.shape,span}).mesh;
      handles.push(view.stage.spawnMesh(mesh,compose(transform,translation(x,y,z))));
    };
    // The upstream festival tree's local origin is the top of a terrain cell.
    if(p.entity.asset==='festivalTree')spawn('festival-tree',.5,.8,.5);
    else if(p.entity.asset==='celebrationFlags') {
      spawn('flag',-1,0,0,0,'pole');spawn('flag',1,0,0,0,'pole');
      spawn('bunting',-1,1.3,0,2);
    } else {
      spawn('lamp',-1,0,0,0,'post');spawn('lamp',1,0,0,0,'post');
      spawn('festival-lights',-1,PROP.lampHeight-PROP.lampLantern*1.77-.07,0,2);
    }
  }
  for(const p of town.placements.filter(p=>p.entity.type==='achievement'&&p.entity.festive&&!celebrationAssets.includes(p.entity.asset))){
    const ground=['grass','daisy','poppy','lavender','road'].includes(p.entity.asset);
    const id=town.shape.structureAt.get(key(p.x,p.y,p.z)),structure=id===undefined?undefined:town.shape.structures.get(id);
    const mesh=structure?allGenerators().build(structure,town.shape,parts).mesh:undefined;
    const loops=ground?[groundOrnamentLoop(p.x,p.y*.8,p.z,p.entity.asset==='road'?1:2)]:mesh?(p.entity.asset==='dock'?[groundOrnamentLoop(p.x,.77,p.z,1)]:ornamentLoops(mesh,structure!.kind==='tree')):[];
    if(loops.length)handles.push(view.stage.spawnMesh(ornamentMesh(loops),identity()));
  }
  return handles;
}
