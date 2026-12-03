import {registerHooks,stripTypeScriptTypes} from 'node:module';
import {readFileSync,existsSync,globSync} from 'node:fs';
import {dirname,resolve} from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
const root=process.env.LITTLECITY_SOURCE;
if(!root)throw new Error('Set LITTLECITY_SOURCE to the upstream checkout.');
registerHooks({
 resolve(spec,ctx,next){
  if(spec.startsWith('@/')||spec.startsWith('.')||spec.startsWith('/')){
   let path=spec.startsWith('@/')?root+'/src/'+spec.slice(2):resolve(ctx.parentURL?dirname(fileURLToPath(ctx.parentURL)):root,spec);
   if(!existsSync(path)||!path.match(/\.(ts|js|mjs|json)$/)){if(existsSync(path+'.ts'))path+='.ts';else if(existsSync(path+'/index.ts'))path+='/index.ts';}
   return next(pathToFileURL(path).href,ctx);
  }
  return next(spec,ctx);
 },
 load(url,ctx,next){
  if(!url.endsWith('.ts'))return next(url,ctx);
  let src=readFileSync(fileURLToPath(url),'utf8'),imports='',counter=0;
  src=src.replace(/import\.meta\.glob(?:<[^>]+>)?\((['"])(.*?)\1[^)]*\)/g,(_,q,pattern)=>{
    if(!pattern.startsWith('/src/'))return '{}';
    const files=globSync(root+pattern).sort();
    return '{'+files.map(f=>{let key='__glob'+counter++;imports+=`import * as ${key} from ${JSON.stringify(f)};\n`;return JSON.stringify(f)+':'+key}).join(',')+'}';
  });
  return {format:'module',source:stripTypeScriptTypes(imports+src,{mode:'transform',disableExperimentalWarning:true}),shortCircuit:true};
 }
});
