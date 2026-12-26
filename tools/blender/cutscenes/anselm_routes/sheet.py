"""Strips side by side: sheet.py FOLDER OUT.jpg LABEL=ROUTE ... (numbers in the label are all a rater sees)"""
import sys,glob
from PIL import Image,ImageDraw,ImageFont
d,out,*R=sys.argv[1:]; W,H=400,225; F=lambda n:ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf",n)
T={'A8':[2.4, 4.0, 5.4, 7.2, 10, 12.5, 14.0, 16.0, 17.6, 18.8, 20.4, 21.8, 23.4, 25.8],'C8':[0.1, 1.9, 3.2, 4.0, 4.6, 5.2, 5.9, 6.4, 7.6, 9.0, 10.8, 12.4, 13.6, 14.7],'C7':[.1,.7,1.9,3.2,3.6,4.0,4.5,5.0,5.5,6.0,6.3,7.2,9.4,10.9],'A7':[2.0,4.0,5.0,6.0,7.0,8.4,10,11.6,12.4,13.8,14.8,15.4,16.4,17.8],'A':[.3,1.4,2.4,3.2,4.0,4.8,5.8,7.2,9.4,11.5,13.2,14.4,15.3,16.2],'C':[.1,.7,1.3,1.9,2.5,3.2,3.8,4.4,5.0,5.8,6.6,7.6,8.8,9.9]}
rows=2; im=Image.new("RGB",(W*7,(H*rows+44)*len(R)),(18,18,20)); g=ImageDraw.Draw(im)
for k,x in enumerate(R):
    lab,r=x.split("="); y=k*(H*rows+44); g.text((8,y+4),lab,font=F(26),fill="white")
    for i,t in enumerate(T.get(r) or T[r[0]]):
        f=glob.glob(f"{d}/{r}_{i:03d}.png")
        if f: im.paste(Image.open(f[0]).convert("RGB").resize((W,H)),((i%7)*W,y+44+(i//7)*H))
        g.text(((i%7)*W+6,y+46+(i//7)*H),f"{t:.1f} s",font=F(18),fill=(255,220,120))
im.save(out,quality=88); print(out,im.size)
