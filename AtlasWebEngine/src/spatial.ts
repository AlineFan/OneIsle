import {CELL_H,SEA_Y} from '@/core/grid';
import type {CameraPose} from '@/render';
import type {Frame,Point} from './model';
// All island views must agree on the sea plane, projection and depth units.
export const WORLD_UNIT=12;
export function islandCamera(pose:CameraPose,f:Frame):CameraPose {
  const s=f.unit/WORLD_UNIT;
  return {...pose,zoom:pose.zoom*s,target:[(pose.target[0]-f.x/WORLD_UNIT)/s+24,((pose.target[1]*CELL_H-SEA_Y)/s+SEA_Y)/CELL_H,(pose.target[2]-f.z/WORLD_UNIT)/s+24]};
}
export function globalHeight(y:number,f:Frame):number{return (y-SEA_Y)*f.unit/WORLD_UNIT+SEA_Y;}
export function globalPoint(p:Point,y:number,f:Frame):[number,number,number]{return [p[0]/WORLD_UNIT,globalHeight(y,f),p[1]/WORLD_UNIT];}
