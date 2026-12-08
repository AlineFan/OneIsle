import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';
const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files']});
try {
 const page=await browser.newPage({viewport:{width:1000,height:700}});
 await page.addInitScript(()=>{window.events=[];window.webkit={messageHandlers:{atlas:{postMessage:m=>window.events.push(m)}}};});
 await page.goto(pathToFileURL(resolve('AtlasWebEngine/dist/atlas/index.html')).href);
 await page.waitForFunction(()=>window.__atlas);
 const world=process.argv[2]?JSON.parse(readFileSync(process.argv[2],'utf8')):{version:1,active:'test',theme:'day',domains:[{id:'test',name:'点击回归',seed:107,green:1,growth:[],polygons:[[[-400,-90],[-100,-130],[80,-80],[360,-120],[420,50],[200,120],[-50,90],[-350,150]]],entities:[]}]};
 const invoke=m=>page.evaluate(m=>window.__atlas.invoke(JSON.stringify(m)),m);
 await invoke({cmd:'syncWorld',world});await invoke({cmd:'setPlacement',enabled:true});
 await invoke({cmd:'focusDomain',id:world.active});
 const anchor=await page.evaluate(()=>window.__atlas.inspect().land.find(p=>p.screen[0]>200&&p.screen[0]<800&&p.screen[1]>200&&p.screen[1]<500));
 assert(anchor,'Domain must expose a visible land anchor');
 const offset=anchor.elevation/Math.tan(50*Math.PI/180)*12;
 const center=[anchor.point[0]-offset*Math.sin(35*Math.PI/180),anchor.point[1]-offset*Math.cos(35*Math.PI/180)];
 let count=0,miss=[];
 for(const zoom of [1.4,5.2,23.3]) {
  await invoke({cmd:'setCamera',point:center,zoom});
  const samples=await page.evaluate(()=>window.__atlas.inspect().land.filter(p=>p.screen[0]>15&&p.screen[0]<985&&p.screen[1]>15&&p.screen[1]<685));
  assert(samples.length>0,`Visible samples required at ${zoom}x`);
  for(const sample of samples.filter((_,i)=>i%Math.max(1,Math.ceil(samples.length/3))===0)){
   await page.evaluate(()=>window.events=[]);
   await page.mouse.click(...sample.screen);
   const result=await page.evaluate(()=>window.events.findLast(e=>e.event==='mapClick'));
   count++;if(result?.domainId!==world.active)miss.push({zoom,sample,result});
  }
 }
 console.log(JSON.stringify({count,miss:miss.slice(0,5),misses:miss.length}));
 assert(count>3);assert.equal(miss.length,0,'Visible land must be clickable at each zoom');
}finally{await browser.close();}
