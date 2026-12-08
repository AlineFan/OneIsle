import {MeshBuilder,PATTERN,type MeshData} from '@/gen/mesh';
import type {Vec3} from '@/core/mat4';
import {lump,tube} from '@/parts/props/kit';
import {bulbColors} from '@/parts/props/festival.part';
import {PALETTE} from '@/style/palette';

// Intersect the actual object surface at a chosen height. This keeps the wire
// against its canopy/roof instead of using a fixed span floating beside it.
export function surfaceLoop(mesh:MeshData,y:number):Vec3[] {
  const p=mesh.position,segments:number[][]=[];
  let minX=Infinity,maxX=-Infinity,minZ=Infinity,maxZ=-Infinity;
  for(let i=0;i<p.length;i+=9){
    const points:number[][]=[];
    for(let j=0;j<3;j++){
      const a=i+j*3,b=i+(j+1)%3*3;
      if((p[a+1]<=y&&p[b+1]>y)||(p[b+1]<=y&&p[a+1]>y)){
        const t=(y-p[a+1])/(p[b+1]-p[a+1]);
        points.push([p[a]+(p[b]-p[a])*t,p[a+2]+(p[b+2]-p[a+2])*t]);
      }
    }
    if(points.length===2){
      segments.push([...points[0],...points[1]]);
      for(const [x,z] of points){minX=Math.min(minX,x);maxX=Math.max(maxX,x);minZ=Math.min(minZ,z);maxZ=Math.max(maxZ,z);}
    }
  }
  const cx=(minX+maxX)/2,cz=(minZ+maxZ)/2,loop:Vec3[]=[];
  for(let i=0;i<32;i++){
    const angle=i*Math.PI/16,ux=Math.cos(angle),uz=Math.sin(angle);
    let radius=-1;
    for(const [x,z,bx,bz] of segments){
      const vx=bx-x,vz=bz-z,det=ux*vz-uz*vx;
      if(Math.abs(det)<1e-9)continue;
      const r=((x-cx)*vz-(z-cz)*vx)/det,s=((x-cx)*uz-(z-cz)*ux)/det;
      if(r>=0&&s>=-1e-7&&s<=1+1e-7)radius=Math.max(radius,r);
    }
    if(radius>=0)loop.push([cx+ux*radius,y,cz+uz*radius]);
  }
  return loop;
}

export function ornamentLoops(mesh:MeshData,tree:boolean):Vec3[][] {
  let bottom=Infinity,top=-Infinity,roof=Infinity;
  for(let i=0;i<mesh.position.length;i+=3){
    const y=mesh.position[i+1];bottom=Math.min(bottom,y);top=Math.max(top,y);
    if([PATTERN.shingles,PATTERN.thatch].includes(mesh.pattern[i/3] as 2|15))roof=Math.min(roof,y);
  }
  const heights=tree?[bottom+(top-bottom)*.48,bottom+(top-bottom)*.72]:[Number.isFinite(roof)?roof+.06:bottom+(top-bottom)*.78];
  return heights.map(y=>surfaceLoop(mesh,y)).filter(loop=>loop.length>=3);
}

export function groundOrnamentLoop(x:number,y:number,z:number,size=2):Vec3[] {
  const corners:Vec3[]=[[x+.08,y+.035,z+.08],[x+size-.08,y+.035,z+.08],[x+size-.08,y+.035,z+size-.08],[x+.08,y+.035,z+size-.08]];
  return corners.flatMap((a,i)=>Array.from({length:8},(_,j)=>{const b=corners[(i+1)%4],t=j/8;return [a[0]+(b[0]-a[0])*t,a[1],a[2]+(b[2]-a[2])*t] as Vec3;}));
}

export function ornamentMesh(loops:Vec3[][]):MeshData {
  const b=new MeshBuilder({ink:'atlas-attached-ornaments'}),colors=bulbColors();
  for(const loop of loops){
    b.with({color:PALETTE.ink,pattern:PATTERN.none},()=>tube(b,[...loop,loop[0]],.006,{seg:3}));
    for(let i=0;i<loop.length;i+=2){
      const [x,y,z]=loop[i],ball=i%8===0,r=ball?.065:.032;
      b.with({color:colors[(i/2)%colors.length],pattern:ball?PATTERN.none:PATTERN.glow},()=>lump(b,x,y,z,r,r,r,{seg:8,rings:4}));
    }
  }
  return b.build();
}
