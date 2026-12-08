import type { Plugin } from 'vite';
import {CAMERA_DISTANCE,CAMERA_NEAR,CAMERA_FAR} from './src/clip';

// Build-time adapters for the pinned upstream revision. Fail closed if its source changes.
// No upstream file is edited; geometry, lighting and material shaders remain Little City's.
export function atlasAdapter(): Plugin {
  return { name: 'onething-atlas-adapter', enforce: 'pre', transform(source, id) {
    const file=id.split('?')[0];
    function replace(from:string,to:string) {
      if (!source.includes(from)) throw new Error(`Atlas adapter no longer matches ${file}: ${from.slice(0,60)}`);
      source=source.replace(from,to);
    }
    const blocked=(terrain:string,index:string)=>`(${terrain} as typeof ${terrain} & {atlasBlocked?:Uint8Array}).atlasBlocked?.[${index}]`;
    if(file.endsWith('/src/rules/life/ship-routes.ts')){
      replace('if (terrain.height[i]! > 0) m[i] = 1;',`if (terrain.height[i]! > 0 || ${blocked('terrain','i')}) m[i] = 1;`);
      return {code:source,map:null};
    }
    if(file.endsWith('/src/rules/life/sea-lanes.fact.ts')){
      replace('for (const cell of kinds.keys()) obstacle[columnIndex(keyX(cell), keyZ(cell))] = 1;',`for(let i=0;i<obstacle.length;i++) if(${blocked('terrain','i')}) obstacle[i]=1;\n  for (const cell of kinds.keys()) obstacle[columnIndex(keyX(cell), keyZ(cell))] = 1;`);
      replace('terrain.height[columnIndex(cx, cz)] === 0 && !blocked.has(columnIndex(cx, cz))',`terrain.height[columnIndex(cx, cz)] === 0 && !${blocked('terrain','columnIndex(cx, cz)')} && !blocked.has(columnIndex(cx, cz))`);
      return {code:source,map:null};
    }
    if(file.endsWith('/src/rules/roles/dock-shape.ts')){
      replace('if (f.terrain.height[columnIndex(x, z)] !== 0) return false;',`if (f.terrain.height[columnIndex(x, z)] !== 0 || ${blocked('f.terrain','columnIndex(x, z)')}) return false;`);
      return {code:source,map:null};
    }
    if (file.endsWith('/src/gen/floor/gardens.ts')) {
      replace('const blooms = bloomsOf(s.seed);',"const chosen=(c.plan.world as typeof c.plan.world & {atlasFlowers?:Map<number,string>}).atlasFlowers?.get(cell); const blooms = chosen ? [chosen,chosen,chosen] : bloomsOf(s.seed);");
      return {code:source,map:null};
    }
    if (file.endsWith('/src/gen/floor/garden.gen.ts')) {
      replace("import { CELL_H, keyX, keyY, keyZ }", "import { CELL_H, keyX, keyY, keyZ, neighbor }");
      replace("import { MeshBuilder }", "import { MeshBuilder, PATTERN }");
      replace("import { linksOf } from './sheet';", "import { linksOf, cellSlab } from './sheet';\nimport { PALETTE } from '@/style/palette';");
      const turf="(plan.world as typeof plan.world & {atlasTurf?:Set<number>}).atlasTurf";
      replace('for (const cell of s.cells) PLANT[role](ctx, cell);', `for (const cell of s.cells) {
        if (${turf}?.has(cell)) {
          const y0=keyY(cell)*CELL_H;
          b.with({color:PALETTE.garden,pattern:PATTERN.none,ink:'ground'},()=>cellSlab(b,cell,d=>ctx.cells.has(neighbor(cell,d)),{y0,y1:y0+FLOOR.gardenLift,round:FLOOR.gardenRound}));
        } else PLANT[role](ctx,cell);
      }`);
      replace("if (f.type !== 'garden-piece' || f.cell === undefined) continue;", `if (f.type !== 'garden-piece' || f.cell === undefined || ${turf}?.has(f.cell)) continue;`);
      replace("f.type === 'floor-link' || f.type === 'garden-piece' ? null : undefined", `f.type === 'floor-link' || f.type === 'garden-piece' || (f.cell !== undefined && ${turf}?.has(f.cell)) ? null : undefined`);
      return {code:source,map:null};
    }
    if (file.endsWith('/src/gen/house/house.gen.ts')) {
      const marker="const persona = personalityOf(s.seed, s.color, role, s.cells.length, tags?.has('rustic') ?? false, structureStyle(plan.world, s));";
      replace(marker,marker+"\n  const atlasRoof=(plan.world as typeof plan.world & {atlasRoofs?:Record<string,string>}).atlasRoofs?.[String(s.id)]; if(atlasRoof){persona.roofColor=atlasRoof;persona.cover='shingles';}");
      return {code:source,map:null};
    }
    if (file.endsWith('/src/render/index.ts')) {
      replace('const renderer = new THREE.WebGLRenderer({','const host=globalThis as typeof globalThis & {__atlasRenderer?: THREE.WebGLRenderer};\n  const renderer = host.__atlasRenderer ?? (host.__atlasRenderer = new THREE.WebGLRenderer({');
      replace('preserveDrawingBuffer: opts.preserveDrawingBuffer ?? false,\n  });','preserveDrawingBuffer: opts.preserveDrawingBuffer ?? false,\n  }));');
      replace('scene.add(paperMesh);','paperMesh.visible=false; scene.add(paperMesh);');
      replace('paperMesh.visible = true;','paperMesh.visible = false;');
      replace('fragmentShader: compositeFragment,\n      uniforms: compositeUniforms,\n      depthTest: false,\n      depthWrite: false,','fragmentShader: compositeFragment,\n      transparent: true,\n      uniforms: compositeUniforms,\n      depthTest: true,\n      depthWrite: true,');
      replace('const compositeUniforms = {','const compositeUniforms = {uAtlasScale:{value:1},');
      replace('renderer.render(postScene, postCamera);','compositeUniforms.uAtlasScale.value=(globalThis as typeof globalThis & {__atlasScale?:number}).__atlasScale ?? 1;\n      renderer.render(postScene, postCamera);');
      replace('renderer.dispose();','/* Shared renderer is owned by the atlas, not this island. */');
      // All island cameras receive the same global pose; local easing must not desynchronise them.
      source=source.replace(/easePose\(shown, goal, [^)]+\)/g,'goal');
      return {code:source,map:null};
    }
    if (file.endsWith('/src/render/shaders/composite.ts')) {
      replace('uniform sampler2D tDepth;','uniform sampler2D tDepth;\nuniform float uAtlasScale;');
      replace('oColor = vec4(g, 1.0);',`if(bg>0.99)discard;
  gl_FragDepth=((texture(tDepth,vUv).r*uDepthRange+uNear-${CAMERA_DISTANCE.toFixed(1)})*uAtlasScale+${CAMERA_DISTANCE.toFixed(1)}-uNear)/uDepthRange;
  oColor = vec4(g, 1.0 - bg);`);
      return {code:source,map:null};
    }
    if (file.endsWith('/src/render/camera.ts')) {
      replace('export const CAMERA_DISTANCE = 200;',`export const CAMERA_DISTANCE = ${CAMERA_DISTANCE};`);
      replace('export const CAMERA_NEAR = CAMERA_DISTANCE - 130;',`export const CAMERA_NEAR = ${CAMERA_NEAR};`);
      replace('export const CAMERA_FAR = CAMERA_DISTANCE + 130;',`export const CAMERA_FAR = ${CAMERA_FAR};`);
      replace('clamp(p.target[1], 0, SIZE_Y)','p.target[1]');
      replace('clamp(p.target[0], -TARGET_MARGIN, SIZE_X + TARGET_MARGIN)','p.target[0]');
      replace('clamp(p.target[2], -TARGET_MARGIN, SIZE_Z + TARGET_MARGIN)','p.target[2]');
      replace('zoom: clamp(p.zoom, zoomMin(aspect), ZOOM_MAX)','zoom: clamp(p.zoom, 0.0001, 10000)');
      replace('clamp(pose.zoom * factor, zoomMin(aspect), ZOOM_MAX)','clamp(pose.zoom * factor, 0.03, 60)');
      return {code:source,map:null};
    }
    if (file.endsWith('/src/gen/terrain/terrain.gen.ts')) {
      replace('return { mesh: terrainChunkMesh(chunk, plan), anchors: {} };',`if (plan.world.seed===2147483646) {
        const b=new MeshBuilder({ink:'atlas-ocean'}).setColor(PALETTE.sea).setPattern(PATTERN.water).setEdge(12);
        if(chunk.cx===0 && chunk.cz===0) b.quad([-10000,SEA_Y,10000],[10000,SEA_Y,10000],[10000,SEA_Y,-10000],[-10000,SEA_Y,-10000]);
        return {mesh:b.build(),anchors:{}};
      }
      const cols:number[]=[];
      for(let z=chunk.z0;z<=chunk.z1;z++) for(let x=chunk.x0;x<=chunk.x1;x++) if(plan.terrain.height[z*48+x]>0) cols.push(z*48+x);
      return {mesh:buildTerrainColumns(cols,plan).build(),anchors:{}};`);
      return {code:source,map:null};
    }
  }};
}
