# App icon: flame inside a dark badge.
from PIL import Image, ImageDraw, ImageFilter
S=1024; im=Image.new('RGBA',(S,S),(13,16,19,255)); d=ImageDraw.Draw(im)
import math
def flame(cx,base,w,h,col,lean=0.0):
    pts=[]
    for i in range(61):
        t=i/60; r=w*math.sin(math.pi*min(1,t*0.92+0.10))**1.1*(1-t)**0.42*1.25; pts.append((cx+lean*h*t*t+r+w*0.16*math.sin(t*7),base-h*t))
    for i in range(60,-1,-1):
        t=i/60; r=w*math.sin(math.pi*min(1,t*0.92+0.10))**1.1*(1-t)**0.42*1.25; pts.append((cx+lean*h*t*t-r+w*0.16*math.sin(t*7),base-h*t))
    d.polygon(pts,fill=col)
d.rounded_rectangle((90,90,S-90,S-90),150,outline=(219,230,38,255),width=30)
flame(512,800,235,600,(226,58,16,255),0.05); flame(530,800,160,410,(255,139,26,255),-0.05); flame(505,800,92,240,(255,222,120,255),0.03)
im=im.resize((512,512),Image.LANCZOS); im.save('icon.png')
f=im.resize((432,432),Image.LANCZOS); f.save('icon_fg.png'); Image.new('RGBA',(432,432),(13,16,19,255)).save('icon_bg.png'); im.resize((192,192),Image.LANCZOS).save('icon_192.png')
