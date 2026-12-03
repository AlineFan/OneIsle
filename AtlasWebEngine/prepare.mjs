import {execFileSync} from 'node:child_process';
import {copyFileSync,mkdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
const vendor=fileURLToPath(new URL('../vendor/littlecity/',import.meta.url));
const revision=execFileSync('git',['-C',vendor,'rev-parse','HEAD'],{encoding:'utf8'}).trim();
if(revision!=='20e20eb8ad312294a5ae8ed83c65f14656f94f4d')throw Error('Little City revision changed; review atlas-adapter.ts before building.');
mkdirSync(vendor+'atlas',{recursive:true});
for(const file of ['index.html','main.ts'])copyFileSync(new URL('./entry/'+file,import.meta.url),vendor+'atlas/'+file);
