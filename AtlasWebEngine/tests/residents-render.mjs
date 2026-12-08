import assert from 'node:assert/strict';
import {mkdirSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';

const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files']});
try {
 const page=await browser.newPage({viewport:{width:900,height:650}}),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
 await page.addInitScript(()=>{Object.defineProperty(document,'hidden',{get:()=>true});window.events=[];window.webkit={messageHandlers:{atlas:{postMessage:m=>window.events.push(m)}}};});
 await page.goto(pathToFileURL(resolve('AtlasWebEngine/dist/atlas/index.html')).href);
 await page.waitForFunction(()=>window.__atlas);
 const object=(id,asset,x,z)=>({id,title:id,type:'achievement',asset,point:[(x+.2-24)*1200/38,(z+.2-24)*1200/38],progress:1,festive:false,rotation:0});
 const world={version:1,active:'island',theme:'day',domains:[{id:'island',name:'住宅与居民',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[]}]};
 async function invoke(cmd){assert.equal(await page.evaluate(cmd=>window.__atlas.invoke(JSON.stringify(cmd)),cmd),'ok');}
 const people=()=>page.evaluate(()=>window.__lcPeople.people.map(p=>({id:p.id,visible:p.visible,leaving:p.leaving,mode:p.mode})));
 await invoke({cmd:'syncWorld',world});assert.equal((await people()).length,0);
 world.domains[0].entities=[object('home','cottage',22,23),object('hall','academyHall',28,23),object('garden','grass',24,23)];
 await invoke({cmd:'syncWorld',world});await invoke({cmd:'setCamera',point:[45,-20],zoom:2});
 assert((await people()).length>0);
 // Newly added households begin indoors. Reopen the saved island to verify
 // the normal settled-day presentation, without a slow software-GPU time loop.
 world.active='settled';world.domains[0].id='settled';await invoke({cmd:'syncWorld',world});
 await invoke({cmd:'setCamera',point:[45,-20],zoom:2});
 const residents=await people();assert(residents.length>0);assert(residents.some(p=>p.visible));
 mkdirSync('.impeccable/review/residents',{recursive:true});
 await page.screenshot({path:'.impeccable/review/residents/day.png'});
 await invoke({cmd:'syncWorld',world:JSON.parse(JSON.stringify(world))});
 assert.deepEqual((await people()).map(p=>p.id),residents.map(p=>p.id));
 await invoke({cmd:'setTheme',theme:'night'});await invoke({cmd:'setCamera',point:[45,-20],zoom:2});
 await page.screenshot({path:'.impeccable/review/residents/night.png'});
 world.domains[0].entities=[];await invoke({cmd:'syncWorld',world});
 assert((await people()).every(p=>p.leaving||p.mode==='gone'));
 world.active='empty';world.domains[0].id='empty';await invoke({cmd:'syncWorld',world});
 assert.equal((await people()).length,0);
 errors.push(...await page.evaluate(()=>window.events.filter(e=>e.event==='error').map(e=>e.message)));
 assert.deepEqual(errors,[]);
 console.log(`PASS: empty island has no residents; homes create ${residents.length} residents; visible geometry, day/night, reload, removal and island disposal`);
}finally{await browser.close();}
