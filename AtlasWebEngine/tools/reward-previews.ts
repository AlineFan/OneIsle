import * as THREE from 'three';
import {createTownView,overrideRegistries} from '@/render';
import {allGenerators} from '@/gen/discover';
import {createSignals} from '@/life/signals';
import {createLife} from '@/life/runtime';
import {applyCalendar} from '@/life/season';
import {PALETTE} from '@/style/palette';
import {atlasPalette} from '../src/palette';
import {buildTown,decorate} from '../src/town';
import type {Domain} from '../src/model';

// The same town recipes, material shaders and ornaments as production. Only the
// surrounding landscape is omitted; this page is a build tool, never shipped.
Object.assign(PALETTE,atlasPalette);
const generators=allGenerators();
overrideRegistries({name:'item-preview',match:()=>true,generators:{...generators,layers:()=>[]}});
const canvas=document.querySelector('canvas')!;
const view=createTownView(canvas,{pixelRatio:1,preserveDrawingBuffer:true,ink:'full'});
view.resize(768,768);
const host=globalThis as typeof globalThis & {__atlasRenderer:THREE.WebGLRenderer;preview:unknown};
let handles:ReturnType<typeof decorate>=[],life:ReturnType<typeof createLife>|undefined;
host.preview=(asset:string,festive:boolean,night:boolean,roof:number)=>{
 handles.forEach(h=>h.release());life?.dispose();
 const domain:Domain={id:'preview',name:'',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[{id:'item',title:'',asset,type:'achievement',point:[0,0],progress:1,festive,rotation:0,roof}]};
 const town=buildTown(domain);
 town.dressing.actors=town.dressing.actors.filter(a=>['water-jet','door-leaf','windmill-sails','mill-cap','window-light'].includes(a.type));
 const signals=createSignals(107);applyCalendar(signals,'spring','clear',true);signals.hold(night?'night':'day');
 view.setTown(town.shape,town.dressing);
 life=createLife(view.stage,signals);life.sync({shape:town.shape,dressing:town.dressing});handles=decorate(view,town);
 const p=town.placements[0];view.setCamera({yaw:35,pitch:50,zoom:5,target:[p.x+1,p.y+1,p.z+1]});
 for(let i=0;i<3;i++){life.update(signals.advance(.016));host.__atlasRenderer.setRenderTarget(null);host.__atlasRenderer.clear(true,true,false);view.render(signals);}
 const copy=document.createElement('canvas');copy.width=canvas.width;copy.height=canvas.height;
 const ctx=copy.getContext('2d')!;ctx.drawImage(canvas,0,0);
 const {data}=ctx.getImageData(0,0,copy.width,copy.height);
 let left=copy.width,top=copy.height,right=0,bottom=0,pixels=0;
 for(let y=0;y<copy.height;y++)for(let x=0;x<copy.width;x++)if(data[(y*copy.width+x)*4+3]>24){left=Math.min(left,x);top=Math.min(top,y);right=Math.max(right,x);bottom=Math.max(bottom,y);pixels++;}
 if(pixels<50||left<2||top<2||right>copy.width-3||bottom>copy.height-3)throw Error(`Invalid/clipped preview: ${asset} ${left},${top},${right},${bottom},${pixels}`);
 const out=document.createElement('canvas');out.width=192;out.height=160;
 const scale=Math.min(180/(right-left+1),148/(bottom-top+1)),w=(right-left+1)*scale,h=(bottom-top+1)*scale;
 out.getContext('2d')!.drawImage(copy,left,top,right-left+1,bottom-top+1,(192-w)/2,(160-h)/2,w,h);
 return {png:out.toDataURL('image/png'),pixels};
};
