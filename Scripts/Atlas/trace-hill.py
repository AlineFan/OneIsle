"""Extract vector ink contours from the user-selected reference; no bitmap is shipped."""
import sys,json
from PIL import Image
import numpy as np,cv2
source=Image.open(sys.argv[1]).convert('RGB')
w,h=source.size
box=[350/960*w,337/600*h,440/960*w,371/600*h]
a=np.array(source.crop(tuple(map(round,box))))
layers=[]
for threshold in [170,135]:
    mask=((a[:,:,0]<threshold)&(a[:,:,1]<threshold+5)).astype('uint8')*255
    contours,_=cv2.findContours(mask,cv2.RETR_LIST,cv2.CHAIN_APPROX_SIMPLE)
    paths=[]
    for c in contours:
        if cv2.contourArea(c)<0.9:continue
        q=cv2.approxPolyDP(c,0.3,True).reshape(-1,2)
        paths.append([[round(float(x)/a.shape[1],5),round(float(y)/a.shape[0],5)] for x,y in q])
    layers.append(paths)
with open(sys.argv[2],'w') as f:json.dump(layers,f,separators=(',',':'))
print(sum(len(p) for layer in layers for p in layer),'vector vertices')
