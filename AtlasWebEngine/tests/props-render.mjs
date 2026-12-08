import assert from 'node:assert/strict';
import {mkdirSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';
const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files']});
try {
 const page=await browser.newPage({viewport:{width:1100,height:760}}),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 // Snapshot one real rendered frame per state; avoid a continuous software-GPU loop.
 await page.addInitScript(()=>{Object.defineProperty(document,'hidden',{get:()=>true});window.events=[];window.webkit={messageHandlers:{atlas:{postMessage:m=>window.events.push(m)}}};});
 await page.goto(pathToFileURL(resolve('AtlasWebEngine/dist/atlas/index.html')).href);
 await page.waitForFunction(()=>window.__atlas);
 const entities=['fountain','stall','marble'].flatMap((asset,i)=>[false,true].map((festive,j)=>({id:`${asset}-${festive}`,title:asset,type:'achievement',asset,point:[(i*6-6)*1200/38,(j*7-3.5)*1200/38],progress:1,festive,rotation:0})));
 entities.push(...[false,true].map((festive,i)=>({id:`dock-${festive}`,title:'dock',type:'achievement',asset:'dock',point:[(43.5-24)*1200/38,(i*6-3)*1200/38],progress:1,festive,rotation:0})));
 const world={version:1,active:'festival',theme:'day',domains:[{id:'festival',name:'节日庆典',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities}]};
 async function invoke(cmd){assert.equal(await page.evaluate(cmd=>window.__atlas.invoke(JSON.stringify(cmd)),cmd),'ok');}
 await invoke({cmd:'syncWorld',world});await invoke({cmd:'setCamera',point:[150,0],zoom:.8});
 mkdirSync('.impeccable/review/props-44',{recursive:true});
 for(const theme of ['day','night']){
  await invoke({cmd:'setTheme',theme});await invoke({cmd:'setCamera',point:[150,0],zoom:.8});await page.waitForTimeout(100);
  const actual=await page.evaluate(()=>window.__atlas.inspect().entities);
  for(const e of entities){
   const hit=actual.find(x=>x.id===e.id);assert(hit,e.id);
   assert(hit.screen[0]>0&&hit.screen[0]<1100&&hit.screen[1]>0&&hit.screen[1]<760,JSON.stringify(hit));
   await page.mouse.move(...hit.screen);await page.waitForTimeout(100);
   assert.equal(await page.evaluate(()=>window.events.filter(e=>e.event==='hover').at(-1)?.id),e.id);
   await page.mouse.click(...hit.screen);await page.waitForTimeout(100);
   assert.equal(await page.evaluate(()=>window.events.filter(e=>e.event==='select').at(-1)?.id),e.id);
  }
  await page.screenshot({path:`.impeccable/review/props-44/${theme}.png`});
 }
 await invoke({cmd:'setPlacement',enabled:true});
 await page.mouse.click(1080,740);
 const waterClick=await page.evaluate(()=>window.events.filter(e=>e.event==='mapClick').at(-1));
 assert.equal(waterClick.domainId,null);assert(waterClick.point?.every(Number.isFinite));
 await invoke({cmd:'setPlacement',enabled:false});
 await invoke({cmd:'syncWorld',world:JSON.parse(JSON.stringify(world))});
 world.domains[0].entities=entities.slice(1);await invoke({cmd:'syncWorld',world});
 assert(!(await page.evaluate(()=>window.__atlas.inspect().entities)).some(e=>e.id==='fountain-false'));
 errors.push(...await page.evaluate(()=>window.events.filter(e=>e.event==='error').map(e=>e.message)));
 assert.deepEqual(errors,[]);assert.equal(await page.locator('#notice').textContent(),'');
 console.log('PASS: fountain, stall, dock, marble; manual ornaments vs focus; day/night, hover, selection, resync and deletion');
}finally{await browser.close();}
