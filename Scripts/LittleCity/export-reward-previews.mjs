// Regenerate picker PNGs using the exact offline map engine, without image generation.
import {mkdirSync,writeFileSync,readFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {execFileSync} from 'node:child_process';
import {build} from '../../vendor/littlecity/node_modules/vite/dist/node/index.js';
import {chromium} from '../../vendor/littlecity/node_modules/playwright/index.mjs';
const revision=execFileSync('git',['-C','vendor/littlecity','rev-parse','HEAD'],{encoding:'utf8'}).trim();
if(revision!=='20e20eb8ad312294a5ae8ed83c65f14656f94f4d')throw Error('Review the new upstream revision before regenerating previews');
const entry=resolve('vendor/littlecity/atlas/rewards.html'),out=resolve('.build/RewardPreviews');
mkdirSync(resolve('vendor/littlecity/atlas'),{recursive:true});
writeFileSync(entry,'<style>html,body{margin:0;background:transparent}</style><canvas></canvas><script type="module" src="../../../AtlasWebEngine/tools/reward-previews.ts"></script>');
await build({configFile:resolve('AtlasWebEngine/vite.config.ts'),plugins:[{name:'preview-alpha',enforce:'pre',transform(source,id){if(id.endsWith('/src/render/index.ts'))return source.replace('alpha: false,','alpha: true,');}}],build:{outDir:out,emptyOutDir:true,rollupOptions:{input:entry}}});
const source=readFileSync('Sources/OneThingCore/AchievementAtlas.swift','utf8');
const kinds=source.match(/case (pineTree,[^\n]+)/)[1].split(',');
const plants=source.match(/static let focusChoices:\[Self\]=\[([^\]]+)\]/)[1].split(',').map(s=>s.trim().slice(1));
const browser=await chromium.launch({headless:true,args:['--allow-file-access-from-files']});
const output=resolve('Sources/OneThingCore/Resources'),manifest={revision,engine:'buildTown + createTownView + decorate',files:[]};
try {
 const page=await browser.newPage({viewport:{width:768,height:768}}),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 await page.goto(pathToFileURL(out+'/atlas/rewards.html').href);await page.waitForFunction(()=>window.preview);
 const roofs=source.match(/static let roofs:\[UInt32\]=\[([^\]]+)\]/)[1].split(',').map(Number);
 for(const festive of [false,true])for(const kind of festive?kinds:plants)for(const theme of ['day','night']){
  const colored=festive && ['cottage','academyHall','barn'].includes(kind);
  for(const roof of colored?roofs:[roofs[0]]){
   const {png,pixels}=await page.evaluate(([k,f,n,r])=>window.preview(k,f,n,r),[kind,festive,theme==='night',roof]);
   const suffix=colored?'-'+roof.toString(16).padStart(6,'0').toUpperCase():'';
   const file=`reward-${kind}-${festive?'manual':'focus'}-${theme}${suffix}.png`;
   writeFileSync(output+'/'+file,Buffer.from(png.split(',')[1],'base64'));manifest.files.push(file);
   console.log(file,pixels);
  }
 }
 if(errors.length)throw Error(errors.join('\n'));
 writeFileSync(output+'/reward-previews.json',JSON.stringify(manifest,null,2)+'\n');
}finally{await browser.close();}
