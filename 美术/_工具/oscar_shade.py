"""奥斯卡式色块：给像素物件的每块同色大区域加低多边形切面（±1 档明暗）、整体受光（左上亮右下暗）、
亮面略暖暗面略冷。小细节（面积小的区域）不动。"""
import colorsys, random
import numpy as np
from PIL import Image
from scipy.spatial import Delaunay
from scipy import ndimage
def shift(c,k):
    r,g,b=[v/255 for v in c]; h,s,v=colorsys.rgb_to_hsv(r,g,b)
    v=max(0,min(1,v*(1+0.055*k))); s=max(0,min(1,s*(1-0.04*k)))
    h=(h+(-0.006*k))%1.0          # lighter -> slightly warmer, darker -> slightly cooler
    return tuple(round(x*255) for x in colorsys.hsv_to_rgb(h,s,v))
def facet(im, cell=9, min_area=40, seed=1, grad=1.0, keep=()):
    random.seed(seed)
    a=np.array(im.convert('RGBA')); H,W=a.shape[:2]
    rgb=a[...,:3].astype(int); alpha=a[...,3]
    key=(rgb[...,0]<<16)|(rgb[...,1]<<8)|rgb[...,2]
    out=a.copy()
    pts=[(gx+random.uniform(-cell*0.38,cell*0.38),gy+random.uniform(-cell*0.38,cell*0.38)) for gy in range(-cell,H+cell,cell) for gx in range(-cell,W+cell,cell)]
    tri=Delaunay(np.array(pts)); yy,xx=np.mgrid[0:H,0:W]
    simp=tri.find_simplex(np.stack([xx.ravel()+0.5,yy.ravel()+0.5],1)).reshape(H,W)
    ftone={i:random.choice([-1,0,0,1]) for i in range(len(tri.simplices))}
    for k in np.unique(key[alpha>0]):
        col=((k>>16)&255,(k>>8)&255,k&255)
        if col in keep: continue
        mask=(key==k)&(alpha>0)
        lab,n=ndimage.label(mask)
        for j in range(1,n+1):
            m=lab==j; area=int(m.sum())
            if area<min_area: continue
            ys,xs=np.nonzero(m); y0,y1,x0,x1=ys.min(),ys.max(),xs.min(),xs.max()
            for y,x in zip(ys,xs):
                g=0.0
                if grad and (x1>x0 or y1>y0):
                    tx=(x-x0)/max(1,x1-x0); ty=(y-y0)/max(1,y1-y0)
                    g=(0.5-(tx*0.4+ty*0.6))*2*grad          # upper-left +, lower-right -
                kk=round(ftone.get(int(simp[y,x]),0)*0.8+g)
                if kk: out[y,x,:3]=shift(col,kk)
    return Image.fromarray(out)
