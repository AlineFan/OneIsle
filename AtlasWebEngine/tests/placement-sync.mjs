import assert from 'node:assert/strict';
import {readFileSync,mkdirSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';
const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files']});
try {
 const page=await browser.newPage({viewport:{width:1000,height:700}}),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(()=>{window.events=[];window.webkit={messageHandlers:{atlas:{postMessage:m=>window.events.push(m)}}};});
 await page.goto(pathToFileURL(resolve('AtlasWebEngine/dist/atlas/index.html')).href);
 await page.waitForFunction(()=>window.__atlas);
 const e=(id,asset,x,z)=>({id,title:id,type:asset==='clock-tower'?'milestone':'achievement',asset,point:[(x+.2-24)*1200/38,(z+.2-24)*1200/38],progress:0,festive:false,rotation:0});
 const world={version:1,active:'test',theme:'day',domains:[{id:'test',name:'相邻目标回归',seed:107,green:1,growth:[],polygons:[[[-600,-600],[600,-600],[600,600],[-600,600]]],entities:[e('goal-a','clock-tower',10,10),e('goal-b','clock-tower',10,12)]}]};
 async function sync(w){
  const result=await page.evaluate(w=>window.__atlas.invoke(JSON.stringify({cmd:'syncWorld',world:w})),w);
  assert.equal(result,'ok',await page.locator('#notice').textContent());
  await page.evaluate(id=>window.__atlas.invoke(JSON.stringify({cmd:'focusDomain',id})),w.active);
  const seen=await page.evaluate(()=>window.__atlas.inspect().entities.map(e=>e.id));
  for(const entity of w.domains.find(d=>d.id===w.active).entities)assert(seen.includes(entity.id),entity.id);
  assert.equal(await page.locator('#notice').textContent(),'');
 }
 await sync(world);
 world.domains[0].entities.push(e('tree','pineTree',13,16),e('house','cottage',16,16),e('grass-a','grass',15,10),e('grass-b','grass',15,11));
 await sync(world);await sync(JSON.parse(JSON.stringify(world)));
 world.domains[0].entities=world.domains[0].entities.filter(e=>e.id!=='goal-a');await sync(world);
 assert(!(await page.evaluate(()=>window.__atlas.inspect().entities.map(e=>e.id))).includes('goal-a'));
 if(process.argv[2])await sync(JSON.parse(readFileSync(process.argv[2],'utf8')));
 await page.waitForTimeout(1500);
 mkdirSync('.impeccable/review/plaza-fix',{recursive:true});
 await page.screenshot({path:'.impeccable/review/plaza-fix/map.png'});
 errors.push(...await page.evaluate(()=>window.events.filter(e=>e.event==='error').map(e=>e.message)));
 assert.deepEqual(errors,[]);
 console.log('PASS: adjacent goals, tree/building/ground-cover sync, reload, deletion, optional saved geometry');
}finally{await browser.close();}
