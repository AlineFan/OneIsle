import * as THREE from 'three';
import {SEA_Y} from '@/core/grid';
import {SOUND_KEY,SOUND_EVENT} from '@/life/sound/volume';
import {islandCamera,globalHeight} from './spatial';
import { createTownView,type TownView,type CameraPose } from '@/render';
import { emptyWorld } from '@/world/world';
import { terrainFromHeights } from '@/terrain/terrain';
import { resolveShape,resolveDressing } from '@/resolve';
import { createSignals } from '@/life/signals';
import { createLife } from '@/life/runtime';
import { applyCalendar } from '@/life/season';
import { PALETTE } from '@/style/palette';
import {atlasPalette} from './palette';
import { frameOf,panPose,project,zoomPose } from '@/render/camera';
import { decodeWorld,frame,local,native,contains,type WorldState,type Domain,type Point } from './model';
import { buildTown,decorate } from './town';

Object.assign(PALETTE,atlasPalette);
const canvas=document.querySelector<HTMLCanvasElement>('#atlas')!;
const host=globalThis as typeof globalThis & {__atlasRenderer:THREE.WebGLRenderer;__atlasScale:number;__atlas:unknown;webkit?:{messageHandlers?:{atlas?:{postMessage(v:unknown):void}}}};
function post(value:object){host.webkit?.messageHandlers?.atlas?.postMessage(value);}
let lastError='';
function report(e:unknown){const message=e instanceof Error?e.message:String(e);if(message===lastError)return;lastError=message;document.querySelector('#notice')!.textContent=message;post({event:'error',message});}
window.addEventListener('error',e=>report(e.error??e.message));
window.addEventListener('unhandledrejection',e=>report(e.reason));
const options={pixelRatio:Math.min(devicePixelRatio,2),preserveDrawingBuffer:true};
const ocean=createTownView(canvas,options),oceanTerrain=terrainFromHeights(2147483646,new Uint8Array(2304));
const oceanShape=resolveShape(emptyWorld(2147483646),oceanTerrain);
ocean.setTown(oceanShape,resolveDressing(oceanShape));
const signals=createSignals(1);applyCalendar(signals,'spring','clear',true);signals.hold('day');
let world:WorldState={version:1,domains:[],active:'',theme:'day'};
let pose:CameraPose={yaw:35,pitch:50,zoom:0.8,target:[0,0,0]},mode='full',placement=false,reduced=false,muted=false;
let width=innerWidth,height=innerHeight,lastTime=0,frames=0;
interface Isle {label:HTMLElement; domain:Domain; signature:string; town:ReturnType<typeof buildTown>;view:TownView;life:ReturnType<typeof createLife>; decorations:ReturnType<typeof decorate>;}
const isles=new Map<string,Isle>();
function setMuted(value:boolean){
  muted=value;
  try{localStorage.setItem(SOUND_KEY,value?'off':'on');}catch{}
  window.dispatchEvent(new CustomEvent(SOUND_EVENT,{detail:!value}));
}
function remove(i:Isle){i.label.remove();i.decorations.forEach(h=>h.release());i.life.dispose();i.view.dispose();}
function visible(d:Domain){const f=frame(d),p=project(frameOf(pose,width,height),[f.x/12,0,f.z/12],width,height);const r=height*pose.zoom*f.unit/12;return p[0]>-r&&p[0]<width+r&&p[1]>-r&&p[1]<height+r;}
function syncVisible(){
  const domains=[...world.domains];
  if(world.origin){const [x,z]=world.origin;domains.push({id:'__origin',name:world.originTitle??'Starting point',seed:71,green:1,growth:[],polygons:[Array.from({length:24},(_,i)=>{const a=i/24*Math.PI*2;return [x+Math.cos(a)*24,z+Math.sin(a)*20] as Point;})],entities:[{id:'__origin',title:world.originTitle??'Starting point',type:'origin',asset:'origin',point:world.origin,progress:1,festive:false,rotation:0}]});}
  const desired=new Set(domains.filter(d=>mode==='mini'?d.id===world.active:visible(d)).map(d=>d.id));
  for(const [id,i] of isles)if(!desired.has(id)){remove(i);isles.delete(id);}
  for(const d of domains.filter(d=>desired.has(d.id))){
    const signature=JSON.stringify([d,domains.map(n=>[n.id,n.polygons])]);let i=isles.get(d.id);
    if(i?.signature===signature)continue;
    const town=buildTown(d,domains);
    if(i){i.decorations.forEach(h=>h.release());i.view.setTown(town.shape,town.dressing);i.life.sync({shape:town.shape,dressing:town.dressing});Object.assign(i,{domain:d,signature,town});}
    else {const view=createTownView(canvas,options);view.resize(width,height);view.setTown(town.shape,town.dressing);const life=createLife(view.stage,signals,d.id==='__origin'?{behaviours:[],systems:[]}:{});life.sync({shape:town.shape,dressing:town.dressing});const label=document.createElement('div');label.className='domain-label';document.body.append(label);i={label,domain:d,signature,town,view,life,decorations:[]};isles.set(d.id,i);}
    i.label.textContent=d.name;i.decorations=decorate(i.view,town);
  }
  if(muted)window.dispatchEvent(new CustomEvent(SOUND_EVENT,{detail:false}));
}
function drawRoutes(){
  const routes=document.querySelector('#routes')!;routes.replaceChildren();if(mode==='mini')return;
  const globalFrame=frameOf(pose,width,height);
  const screen=(p:Point)=>{for(const i of isles.values()){if(!contains(p,i.domain.polygons))continue;const [x,z]=local(p,i.town.frame),h=i.town.terrain.height[Math.floor(z)*48+Math.floor(x)]??0;return i.view.worldToScreen([x,h*.8+.02,z]);}return project(globalFrame,[p[0]/12,SEA_Y,p[1]/12],width,height);};
  for(const e of world.domains.flatMap(d=>d.entities).filter(e=>e.route?.length)){
    const line=document.createElementNS('http://www.w3.org/2000/svg','polyline');line.setAttribute('points',e.route!.map(p=>screen(p).join(',')).join(' '));routes.append(line);
  }
}
function applyCamera(){
  ocean.setCamera(pose);
  for(const i of isles.values()){
    const f=i.town.frame;
    i.view.setCamera(islandCamera(pose,f));
    const [x,y]=i.view.worldToScreen([24,i.domain.id==='__origin'?2:7,24]);i.label.style.transform=`translate(${x}px,${y}px) translate(-50%,-100%)`;i.label.hidden=mode==='mini';
  }
  drawRoutes();
}
function cameraEnd(){post({event:'cameraEnd',point:[pose.target[0]*12,pose.target[2]*12],zoom:pose.zoom*height/576});}
function resize(){width=Math.max(1,innerWidth);height=Math.max(1,innerHeight);ocean.resize(width,height);for(const i of isles.values())i.view.resize(width,height);applyCamera();}
window.addEventListener('resize',()=>{resize();syncVisible();});
function focus(id:string){const d=world.domains.find(d=>d.id===id);if(!d)return;const f=frame(d);pose={...pose,target:[f.x/12,0,f.z/12],zoom:Math.min(width/height,1)*12/f.unit*.8};syncVisible();applyCamera();cameraEnd();}
function theme(value:'day'|'night'){
  world.theme=value;signals.hold(value);document.body.dataset.theme=value;
  for(const i of isles.values()){i.decorations.forEach(h=>h.release());i.decorations=decorate(i.view,i.town);}
}
function sync(value:unknown){const next=decodeWorld(value);world=next;syncVisible();theme(next.theme);applyCamera();lastError='';document.querySelector('#notice')!.textContent='';if(document.hidden)renderFrame(0);post({event:'synced',domains:world.domains.length,entities:world.domains.reduce((n,d)=>n+d.entities.length,0)});}
function hit(x:number,y:number){
  let best:{isle:Isle;point:Point;distance:number}|undefined;
  for(const isle of isles.values()){
    const ray=isle.view.screenToRay(x,y);
    const r=new THREE.Ray(new THREE.Vector3(...ray.origin),new THREE.Vector3(...ray.dir)),p=new THREE.Vector3(),a=new THREE.Vector3(),b=new THREE.Vector3(),c=new THREE.Vector3();
    for(const {tri} of isle.town.tops){
      if(!r.intersectTriangle(a.set(...tri[0]),b.set(...tri[1]),c.set(...tri[2]),false,p))continue;
      const point=native([p.x,p.z],isle.town.frame);if(!contains(point,isle.domain.polygons))continue;
      const f=frameOf(pose,width,height),dx=point[0]/12-f.eye[0],dz=point[1]/12-f.eye[2],gy=globalHeight(p.y,isle.town.frame);
      const depth=dx*f.forward[0]+(gy-f.eye[1])*f.forward[1]+dz*f.forward[2];
      if(!best||depth<best.distance)best={isle,point,distance:depth};
    }
  }
  return best;
}
function entityAt(x:number,y:number){
  const hits=[...isles.values()].flatMap(i=>i.town.placements.filter(p=>p.entity.type!=='origin').map(p=>{
    const tall=['clock-tower','lighthouse','watchtower'].includes(p.entity.asset)?5:(p.entity.asset==='festivalTree'?3:2);
    const base=i.view.worldToScreen([p.x+.5,p.y*.8,p.z+.5]),top=i.view.worldToScreen([p.x+.5,p.y*.8+tall,p.z+.5]);
    const dx=top[0]-base[0],dy=top[1]-base[1],t=Math.max(0,Math.min(1,((x-base[0])*dx+(y-base[1])*dy)/(dx*dx+dy*dy||1)));
    const side=i.view.worldToScreen([p.x+1.5,p.y*.8,p.z+.5]),radius=Math.max(14,Math.hypot(side[0]-base[0],side[1]-base[1]));
    return {entity:p.entity,distance:Math.hypot(x-base[0]-t*dx,y-base[1]-t*dy)/radius};
  })).sort((a,b)=>a.distance-b.distance);
  return hits[0]?.distance<1?hits[0].entity:undefined;
}
function selectAt(x:number,y:number){
  if(!placement){const entity=entityAt(x,y);if(entity){post({event:'select',type:entity.type,id:entity.id});return;}}
  const found=hit(x,y);
  if(found)post({event:placement?'mapClick':'domainClick',domainId:found.isle.domain.id,point:found.point});
  else if(placement){
    const ray=ocean.screenToRay(x,y),t=(SEA_Y-ray.origin[1])/ray.dir[1];
    const point:Point=[(ray.origin[0]+t*ray.dir[0])*12,(ray.origin[2]+t*ray.dir[2])*12];
    post({event:'mapClick',domainId:null,...(Number.isFinite(t)&&t>=0?{point}:{})});
  }
}
let drag:{x:number;y:number;startX:number;startY:number;moved:boolean;orbit:boolean}|null=null;
canvas.addEventListener('pointerdown',e=>{if(mode==='mini'){post({event:'openMap'});return;}drag={x:e.clientX,y:e.clientY,startX:e.clientX,startY:e.clientY,moved:false,orbit:e.button===2||e.altKey};if(e.isTrusted)canvas.setPointerCapture(e.pointerId);});
canvas.addEventListener('pointermove',e=>{if(!drag){if(mode==='full'&&!placement){const entity=entityAt(e.clientX,e.clientY);post({event:'hover',type:entity?.type,id:entity?.id,screen:[e.clientX,e.clientY]});}return;}const dx=e.clientX-drag.x,dy=e.clientY-drag.y;if(Math.hypot(e.clientX-drag.startX,e.clientY-drag.startY)>4)drag.moved=true;if(drag.moved){pose=drag.orbit?{...pose,yaw:pose.yaw+dx*.35,pitch:Math.min(80,Math.max(20,pose.pitch+dy*.2))}:panPose(pose,dx,dy,width,height);applyCamera();}drag.x=e.clientX;drag.y=e.clientY;});
canvas.addEventListener('pointerup',e=>{if(!drag)return;if(!drag.moved)selectAt(e.clientX,e.clientY);else{syncVisible();applyCamera();cameraEnd();}drag=null;});
canvas.addEventListener('pointerleave',()=>post({event:'hover'}));
canvas.addEventListener('pointercancel',()=>{drag=null;});canvas.addEventListener('contextmenu',e=>e.preventDefault());
canvas.addEventListener('wheel',e=>{if(mode==='mini')return;e.preventDefault();pose=zoomPose(pose,Math.exp(-e.deltaY*.0012),width,height,e.clientX,e.clientY);syncVisible();applyCamera();cameraEnd();},{passive:false});
host.__atlas={invoke(json:string){try{const m=JSON.parse(json);switch(m.cmd){
  case 'syncWorld':sync(m.world);break;
  case 'setMuted':setMuted(Boolean(m.muted));break;
  case 'setTheme':theme(m.theme==='night'?'night':'day');break;
  case 'focusDomain':focus(m.id);break;
  case 'setCamera':pose={...pose,zoom:Math.max(.03,m.zoom*576/height),target:[m.point[0]/12,0,m.point[1]/12]};syncVisible();applyCamera();if(document.hidden)renderFrame(0);break;
  case 'setPlacement':placement=Boolean(m.enabled);canvas.style.cursor=placement?'crosshair':'grab';break;
  case 'setCameraMode':mode=m.mode==='mini'?'mini':'full';syncVisible();applyCamera();break;
  case 'setReducedMotion':reduced=Boolean(m.enabled);break;
  default:throw Error('Unknown atlas command');
}return 'ok';}catch(e){report(e);return 'error';}},inspect(){return {muted,canvases:document.querySelectorAll('canvas').length,contexts:1,domains:world.domains.map(d=>d.id),visible:[...isles.keys()],land:[...isles.values()].flatMap(i=>{const samples=[];for(let z=8;z<40;z+=2)for(let x=8;x<40;x+=2){const h=i.town.terrain.height[z*48+x],p=native([x+.5,z+.5],i.town.frame);if(h&&contains(p,i.domain.polygons))samples.push({domainId:i.domain.id,point:p,elevation:globalHeight(h*.8,i.town.frame),screen:i.view.worldToScreen([x+.5,h*.8,z+.5])});}return samples;}),entities:[...isles.values()].flatMap(i=>i.town.placements.map(p=>({id:p.entity.id,type:p.entity.type,screen:i.view.worldToScreen([p.x+.5,p.y*.8+1,p.z+.5])}))),frames};}};
function renderFrame(dt:number){
  try {const s=signals.advance(dt);host.__atlasRenderer.setRenderTarget(null);host.__atlasRenderer.clear(true,true,false);host.__atlasScale=1;ocean.render(signals);
    const f=frameOf(pose,width,height);const ordered=[...isles.values()].sort((a,b)=>{const ac=a.town.frame,bc=b.town.frame;return (bc.x-ac.x)*f.forward[0]+(bc.z-ac.z)*f.forward[2];});
    for(const i of ordered){i.life.update(s);host.__atlasScale=i.town.frame.unit/12;i.view.render(signals);}frames++;
  }catch(e){report(e);}
}
function loop(now:number){requestAnimationFrame(loop);if(document.hidden||now-lastTime<1000/(mode==='mini'?12:30))return;const dt=reduced?0:Math.min(.05,(now-lastTime)/1000);lastTime=now;renderFrame(dt);}
resize();requestAnimationFrame(loop);post({event:'ready',version:1});
window.addEventListener('pagehide',()=>{for(const i of isles.values())remove(i);ocean.dispose();host.__atlasRenderer.dispose();});
