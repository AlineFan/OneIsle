import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';
const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files','--mute-audio']});
try {
 const page=await browser.newPage({viewport:{width:800,height:600}}),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(()=>{
  window.masterParams=[];window.soundEvents=[];
  const connect=AudioNode.prototype.connect;
  AudioNode.prototype.connect=function(destination,...args){
   if(this instanceof GainNode && destination instanceof AudioDestinationNode)window.masterParams.push(this.gain);
   return connect.call(this,destination,...args);
  };
  const target=AudioParam.prototype.setTargetAtTime;
  AudioParam.prototype.setTargetAtTime=function(value,...args){this.lastTarget=value;return target.call(this,value,...args);};
  window.addEventListener('lc:sound',e=>window.soundEvents.push(e.detail));
 });
 await page.goto(pathToFileURL(resolve('AtlasWebEngine/dist/atlas/index.html')).href);
 await page.waitForFunction(()=>window.__atlas);
 const invoke=m=>page.evaluate(m=>window.__atlas.invoke(JSON.stringify(m)),m);
 const domain={id:'a',name:'静音测试',seed:107,green:1,growth:[],polygons:[[[-200,-100],[200,-100],[200,100],[-200,100]]],entities:[]};
 const world={version:1,active:'a',theme:'day',domains:[domain]};
 await invoke({cmd:'setMuted',muted:true});await invoke({cmd:'syncWorld',world});
 await page.evaluate(()=>window.dispatchEvent(new PointerEvent('pointerdown')));
 assert.equal(await page.evaluate(()=>window.masterParams.length),0,'Initially muted map must not start audio on click');
 await invoke({cmd:'setMuted',muted:false});
 await page.evaluate(()=>window.dispatchEvent(new PointerEvent('pointerdown')));
 assert(await page.evaluate(()=>window.masterParams.length>=3),'Original ambient, mischief and raid audio masters must be exercised');
 assert(await page.evaluate(()=>window.masterParams.every(p=>(p.lastTarget ?? p.value)>0)));
 await invoke({cmd:'setMuted',muted:true});
 assert(await page.evaluate(()=>window.masterParams.every(p=>p.lastTarget===0)),'All existing masters are silenced');
 world.domains.push({...domain,id:'b',polygons:domain.polygons.map(poly=>poly.map(([x,z])=>[x+420,z]))});
 await invoke({cmd:'syncWorld',world});
 await page.evaluate(()=>window.dispatchEvent(new PointerEvent('pointerdown')));
 assert(await page.evaluate(()=>window.masterParams.every(p=>p.lastTarget===0)),'New islands must not reset mute');
 assert.equal(await page.evaluate(()=>localStorage.getItem('little-city.sound')),'off');
 assert.equal(await page.evaluate(()=>window.__atlas.inspect().muted),true);
 await invoke({cmd:'setMuted',muted:false});
 assert(await page.evaluate(()=>window.masterParams.every(p=>(p.lastTarget ?? p.value)>0)),'Unmute restores audio');
 assert.deepEqual(errors,[]);
 console.log('PASS: initial mute, live audio master mute/unmute, new island sync, stored sound flag');
}finally{await browser.close();}
