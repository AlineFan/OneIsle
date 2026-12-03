import assert from 'node:assert/strict';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';
import {mkdirSync,writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
const output=resolve('.impeccable/review/web-engine');mkdirSync(output,{recursive:true});
const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files']});
const page=await browser.newPage({viewport:{width:1100,height:760},deviceScaleFactor:1});
const errors=[],network=[];page.on('pageerror',e=>errors.push(e.message));page.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,400));});page.on('request',r=>{if(/^https?:/.test(r.url()))network.push(r.url());});
await page.addInitScript(()=>{window.events=[];window.webkit={messageHandlers:{atlas:{postMessage:m=>window.events.push(m)}}};});
await page.goto(pathToFileURL(resolve('AtlasWebEngine/dist/atlas/index.html')).href);
await page.waitForFunction(()=>window.__atlas,{timeout:30000});
function island(id,cx,cy){return {id,name:id,seed:107+cx,green:1,growth:[],polygons:[Array.from({length:80},(_,i)=>{const a=i/80*Math.PI*2,r=190*(1+.15*Math.sin(3*a)+.08*Math.cos(5*a));return [cx+Math.cos(a)*r,cy+Math.sin(a)*r*.7];})],entities:[{id:id+'-barn',type:'achievement',title:'谷仓',asset:'barn',point:[cx-60,cy],progress:1,festive:true,rotation:0},{id:id+'-light',type:'checkpoint',title:'灯塔',asset:'lighthouse',point:[cx+60,cy],progress:1,festive:false,rotation:0}]};}
const world={version:1,origin:[-550,0],active:'A',theme:'day',domains:[island('A',-240,0),island('B',240,30),island('C',20,370)]};
await page.evaluate(w=>window.__atlas.invoke(JSON.stringify({cmd:'syncWorld',world:w})),world);
await page.evaluate(()=>window.__atlas.invoke(JSON.stringify({cmd:'setCamera',point:[0,120],zoom:.65})));
await page.waitForTimeout(4000);
await page.screenshot({path:output+'/day.png'});
await page.evaluate(()=>window.__atlas.invoke(JSON.stringify({cmd:'setTheme',theme:'night'})));
await page.waitForTimeout(1200);await page.screenshot({path:output+'/night.png'});
// Real pointer events exercise selection, hover, and land placement after zoom.
let inspect=await page.evaluate(()=>window.__atlas.inspect());
assert(inspect.frames>0,'Engine must render actual frames');assert.equal(inspect.canvases,1);
const entity=inspect.entities[0];await page.mouse.click(...entity.screen);
await page.waitForFunction(id=>window.events.some(e=>e.event==='select'&&e.id===id),entity.id);
await page.mouse.move(...entity.screen);
await page.waitForFunction(id=>window.events.some(e=>e.event==='hover'&&e.id===id),entity.id);
await page.evaluate(()=>{window.__atlas.invoke(JSON.stringify({cmd:'setCamera',point:[-240,0],zoom:3}));window.__atlas.invoke(JSON.stringify({cmd:'setPlacement',enabled:true}));});
await page.waitForTimeout(500);inspect=await page.evaluate(()=>window.__atlas.inspect());
const sample=inspect.land.find(p=>p.screen[0]>20&&p.screen[0]<1080&&p.screen[1]>20&&p.screen[1]<740);
assert(sample,'Visible land sample at 3x');await page.mouse.click(...sample.screen);
await page.waitForFunction(()=>window.events.some(e=>e.event==='mapClick'&&e.point));
const clicked=await page.evaluate(()=>window.events.findLast(e=>e.event==='mapClick'));
assert.equal(clicked.domainId,sample.domainId);assert(Math.hypot(clicked.point[0]-sample.point[0],clicked.point[1]-sample.point[1])<1);
// High zoom on a large displaced domain, then orbit and pan: use actual visible land clicks.
const large=island('large',700,2100);large.polygons=large.polygons.map(poly=>poly.map(([x,z])=>[700+(x-700)*3,2100+(z-2100)*3]));large.entities=[];
await page.evaluate(w=>window.__atlas.invoke(JSON.stringify({cmd:'syncWorld',world:w})),{version:1,origin:[300,1700],active:'large',theme:'day',domains:[large]});
await page.evaluate(()=>window.__atlas.invoke(JSON.stringify({cmd:'focusDomain',id:'large'})));
const center=(await page.evaluate(()=>window.__atlas.inspect())).land.find(s=>s.domainId==='large');
assert(center);
const offset=center.elevation/Math.tan(50*Math.PI/180)*12;
await page.evaluate(p=>window.__atlas.invoke(JSON.stringify({cmd:'setCamera',point:p,zoom:23.3})),[center.point[0]-offset*Math.sin(35*Math.PI/180),center.point[1]-offset*Math.cos(35*Math.PI/180)]);
for(let pass=0;pass<3;pass++){
  if(pass===1){await page.keyboard.down('Alt');await page.mouse.move(550,380);await page.mouse.down();await page.mouse.move(580,395);await page.mouse.up();await page.keyboard.up('Alt');}
  if(pass===2){await page.mouse.move(550,380);await page.mouse.down();await page.mouse.move(510,405);await page.mouse.up();}
  const s=(await page.evaluate(()=>window.__atlas.inspect())).land.find(p=>p.screen[0]>30&&p.screen[0]<1070&&p.screen[1]>40&&p.screen[1]<720);
  assert(s,'Visible high-zoom land after camera interaction');
  await page.evaluate(()=>window.events=[]);await page.mouse.click(...s.screen);
  const e=await page.evaluate(()=>window.events.findLast(e=>e.event==='mapClick'));
  assert(e?.point,'High zoom land must remain clickable');assert.equal(e.domainId,'large');assert(Math.hypot(e.point[0]-s.point[0],e.point[1]-s.point[1])<1);
}
await page.screenshot({path:output+'/placement-23x.png'});
// Resync replaces only changed entities and domains; no old building remains selectable.
world.domains[0].entities=[];world.domains.pop();
await page.evaluate(w=>window.__atlas.invoke(JSON.stringify({cmd:'syncWorld',world:w})),world);
const state=await page.evaluate(()=>({inspect:window.__atlas.inspect(),events:window.events}));
assert.deepEqual(state.inspect.domains,['A','B']);assert(!state.inspect.entities.some(e=>e.id===entity.id));
errors.push(...state.events.filter(e=>e.event==='error').map(e=>e.message));
writeFileSync(output+'/results.json',JSON.stringify({errors,network,...state},null,2));console.log(JSON.stringify({errors,network,frames:state.inspect.frames,domains:state.inspect.domains,checks:['one canvas','rendered frames','offline','selection','hover','3x placement coordinates','23.3x placement after orbit and pan','delete resync','day/night']}));
await browser.close();if(errors.length||network.length)process.exitCode=1;
