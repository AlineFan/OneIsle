"""Trace the approved reference's tree silhouettes and ink into native vector fills."""
import sys,json
from PIL import Image
import cv2,numpy as np
im=Image.open(sys.argv[1]).convert('RGB')
# Coordinates in the approved 1586 × 992 reference, including the small pine companion.
shapes={
 'pine':[(873,250),(878,258),(879,264),(884,273),(885,280),(888,286),(887,294),(879,298),(868,296),(864,303),(855,303),(850,299),(850,292),(853,284),(857,277),(860,272),(863,276),(866,266),(869,258)],
 'oak':[(856,346),(864,344),(873,348),(879,355),(881,365),(880,373),(873,378),(868,379),(870,384),(866,385),(864,379),(857,379),(848,376),(842,371),(840,364),(842,355),(849,350)]
}
result={}
for name,points in shapes.items():
 x0=min(p[0] for p in points);y0=min(p[1] for p in points);w=max(p[0] for p in points)-x0+1;h=max(p[1] for p in points)-y0+1
 crop=im.crop((x0,y0,x0+w,y0+h));mask=np.zeros((h,w),np.uint8)
 cv2.fillPoly(mask,[np.array([(x-x0,y-y0) for x,y in points],np.int32)],255)
 # Seven original pigment tones retain the engraved strokes without a bitmap asset.
 q=crop.quantize(colors=7,method=Image.Quantize.MEDIANCUT);labels=np.array(q);pal=q.getpalette();layers=[]
 order=sorted(range(7),key=lambda i:sum(pal[i*3:i*3+3]),reverse=True)
 for rank,i in enumerate(order):
  cumulative=np.isin(labels,order[rank:])&(mask>0)
  enlarged=cv2.resize(cumulative.astype('uint8')*255,None,fx=4,fy=4,interpolation=cv2.INTER_NEAREST)
  contours,_=cv2.findContours(enlarged,cv2.RETR_LIST,cv2.CHAIN_APPROX_SIMPLE)
  paths=[]
  for c in contours:
   if cv2.contourArea(c)<1:continue
   pts=cv2.approxPolyDP(c,0.35,True).reshape(-1,2)
   paths.append([[float(x)/4-w/2,float(y)/4-h] for x,y in pts])
  layers.append({'color':pal[i*3:i*3+3],'paths':paths})
 result[name]={'width':w,'height':h,'outline':[[x-x0-w/2,y-y0-h] for x,y in points],'layers':layers}
with open(sys.argv[2],'w') as f:json.dump(result,f,separators=(',',':'))
print({n:sum(len(p) for l in v['layers'] for p in l['paths']) for n,v in result.items()})
