"""把 anomaly_gallery 截出来的图拼成总览图：每格一张监控画面，下面写怪异的中文名字和 id。
用法：python3 怪异总览图.py <截图文件夹> <输出文件夹> [每张几格，默认 24]"""
import sys, os, json, glob
from PIL import Image, ImageDraw, ImageFont
HERE=os.path.dirname(os.path.abspath(__file__))
ROOT=os.path.dirname(os.path.dirname(HERE))
A={a['id']:a for a in json.load(open(os.path.join(ROOT,'meme','Data','anomalies.json')))}
src,out=sys.argv[1],sys.argv[2]; per=int(sys.argv[3]) if len(sys.argv)>3 else 24
os.makedirs(out,exist_ok=True)
font=ImageFont.truetype(os.path.join(ROOT,'meme','Shared','PixelFont.ttf'),14)
fs=sorted(glob.glob(src+'/*.png')); cols=6; tw,th=242,212; lab=36
for k in range(0,len(fs),per):
    chunk=fs[k:k+per]; rows=(len(chunk)+cols-1)//cols
    sheet=Image.new('RGB',(cols*(tw+6)+6,rows*(th+lab+6)+6),(24,20,32)); d=ImageDraw.Draw(sheet)
    for i,f in enumerate(chunk):
        x=6+(i%cols)*(tw+6); y=6+(i//cols)*(th+lab+6)
        im=Image.open(f).convert('RGB').resize((tw,th)); sheet.paste(im,(x,y))
        aid=os.path.basename(f)[4:-4]; a=A.get(aid,{})
        d.text((x+2,y+th+2),a.get('name',aid)[:16],font=font,fill=(236,232,220))
        d.text((x+2,y+th+19),aid,font=font,fill=(150,146,170))
    sheet.save(f'{out}/总览_{k//per+1:02d}.png')
print(len(fs),'张 →',out)
