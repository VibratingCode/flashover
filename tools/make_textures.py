"""Generates the tiling surface atlas (albedo+roughness, normal+height), the noise map and the smoke sprite."""
import numpy as np
from PIL import Image
S=512; rng=np.random.default_rng(7)
yy,xx=np.mgrid[0:S,0:S]/S
def noise(beta=1.6,lo=1,hi=256,ax=1.0,ay=1.0,seed=0):
    r=np.random.default_rng(seed); f=np.fft.fft2(r.normal(size=(S,S)))
    ky,kx=np.meshgrid(np.fft.fftfreq(S)*S,np.fft.fftfreq(S)*S,indexing='ij'); k=np.hypot(kx*ax,ky*ay); k[0,0]=1
    a=k**-beta; a[(k<lo)|(k>hi)]=0; n=np.fft.ifft2(f*a).real; n-=n.mean(); n/=n.std()+1e-9; return np.clip(n*0.22+0.5,0,1)
def H(ix,s=0): v=np.sin(ix*127.1+s*311.7)*43758.5453; return v-np.floor(v)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def nrm(h,k):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*k; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*k
    n=np.dstack([-dx,-dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True); return n
L=[]
def add(col,rough,h,k,tint=None):
    c=np.repeat(col[:,:,None],3,2) if col.ndim==2 else col
    L.append((np.clip(c,0,1),np.clip(np.broadcast_to(rough,(S,S)),0,1),nrm(h,k),np.clip(h,0,1)))
f=noise(1.2,2,200,seed=1); m=noise(1.9,1,40,seed=2)
add(.5+.06*(f-.5)+.05*(m-.5),.5+.2*(f-.5),f,.6)                                    #0 plain
# 1 planks, 10 rows
R=10; row=np.floor(yy*R); off=H(row,1); b=xx*1.0+off; seg=np.floor(b*1.0+H(row,2)); fx=(b+H(row,2))%1; r=H(row*7+np.floor(b)%1,3)
r=H(row,5); r2=np.where(((xx+off)%1)<.5,H(row,6),H(row,7)); g=noise(1.1,2,250,ax=1.3,ay=.09,seed=3); g2=noise(1.5,2,250,ax=1.0,ay=.05,seed=4)
fy=(yy*R)%1; e=np.minimum(fy,1-fy); jx=np.minimum((xx+off)%.5,.5-(xx+off)%.5); gap=ss(0,.05,e)*ss(0,.004,jx)
add((.38+.17*r2+.24*(g-.5)+.18*(g2-.5))*(.35+.65*gap),.5+.3*(g-.5)+.25*(1-gap),gap*.7+g*.12,2.2)
# 2 lap siding 8 laps
r=(1-yy)*8%1; g=noise(1.2,2,200,ax=1,ay=.1,seed=5)
add((.47+.08*(g-.5))*(.55+.45*ss(0,.10,r)),.55+.1*(g-.5),(1-r)*.9+g*.03,2.5)
# 3 brick 6x16
bx=xx*6; by=yy*16; bx=bx+.5*(np.floor(by)%2); i=np.floor(bx)%6; j=np.floor(by); fx=bx%1; fy=by%1; g=noise(1.1,3,250,seed=6)
mt=ss(.02,.06,np.minimum(fx,1-fx)+.02*(g-.5))*ss(.06,.16,np.minimum(fy,1-fy)+.05*(g-.5)); rr=H(i+j*17,1)
c=(.33+.34*rr+.3*(g-.5)); col=np.dstack([c*mt+.62*(1-mt)*(.9+.2*g)]*3); add(col[:,:,0],.85+.1*g,mt*.8+g*.2,3.5)
# 4 shingles
bx=xx*6; by=yy*8; bx=bx+.5*(np.floor(by)%2); i=np.floor(bx)%6; j=np.floor(by); fx=bx%1; fy=by%1; g=noise(.6,8,256,seed=7)
add((.3+.32*H(i+j*13,2)+.35*(g-.5))*(.35+.65*ss(0,.05,np.minimum(fx,1-fx)))*(.5+.5*ss(0,.22,1-fy)),.9,fy*.8+g*.15,3)
# 5 tile 4x4
fx=xx*4%1; fy=yy*4%1; i=np.floor(xx*4)+np.floor(yy*4)*9; mt=ss(.012,.03,np.minimum(np.minimum(fx,1-fx),np.minimum(fy,1-fy))); g=noise(1.8,1,60,seed=8)
add((.50+.05*H(i,3)+.1*(g-.5))*mt+.28*(1-mt),.25+.6*(1-mt)+.1*(g-.5),mt,2.0)
# 6 woven fabric
w=np.sin(xx*2*np.pi*48)*np.sin(yy*2*np.pi*48); g=noise(1.5,1,90,seed=9)
add(.47+.09*w+.16*(g-.5),.9,.5+.25*w+.3*(g-.5),1.6)
# 7 furniture timber
g=noise(1.4,1,250,ax=1.2,ay=.08,seed=10); ring=.5+.5*np.sin(noise(2.2,1,20,ax=1,ay=.12,seed=11)*60)
add(.44+.26*(g-.5)+.10*(ring-.5),.45+.2*ring,ring*.3+g*.2,.8)
# 8 carpet
g=noise(.35,20,256,seed=12); l=noise(1.8,1,12,seed=13); add(.46+.42*(g-.5)+.16*(l-.5),1.0,g,2.4)
# 9 drywall
g=noise(1.0,6,200,seed=14); l=noise(2,1,8,seed=15); add(.5+.02*(g-.5)+.04*(l-.5),.85,g,.5)
# 10 concrete
g=noise(1.3,1,250,seed=16); s=noise(.3,30,256,seed=17); add(.46+.3*(g-.5)+.12*(s-.5),.92,s*.5+g*.5,1.2)
# 11 asphalt
s=noise(.2,40,256,seed=18); l=noise(1.7,1,16,seed=19); add(.42+.4*(s-.5)+.24*(l-.5),.9-.1*l,s,2.6)
# 12 lawn
s=noise(.7,8,256,seed=20); l=noise(1.7,1,12,seed=21); v=(.38+.5*(s-.5)+.25*(l-.5)); add(np.dstack([v*(.98+.25*(l-.5)),v,v*(.95-.2*(l-.5))]),1.0,s,3)
# 13 diamond plate 8x8
fx=np.abs(xx*8%1-.5); fy=np.abs(yy*8%1-.5); o=(np.floor(xx*8)+np.floor(yy*8))%2; d=np.where(o>.5,np.maximum(fx*3.4,fy),np.maximum(fy*3.4,fx)); h=ss(.45,.3,d)
add(.5+.06*h,.4-.1*h,h,2)
# 14 chevron: value picks colour in shader
s=((np.abs(xx-.5)*2+yy*1)*2%1>.5).astype(float); add(s*.9+.05,.35,s*.0,0)
add(np.full((S,S),.5),.3,f*0,0)                                                      #15 reflective
g=noise(1.2,3,250,ax=.14,ay=1,seed=22); add(.42+.6*(g-.5),1,g,4)                     #16 bark
g=noise(1.1,4,200,seed=23); l=noise(1.6,2,30,seed=24); add(.36+.75*(g-.5)+.4*(l-.5),.95,g*.6+l*.4,4) #17 foliage
# 18 books
c=np.zeros((S,S,3)); h=np.zeros((S,S)); r=np.random.default_rng(3); x=0
while x<S:
    w=int(r.integers(14,34)); hue=r.random(); v=.25+.4*r.random(); col=np.array([v*(.6+.6*r.random()),v*(.5+.5*r.random()),v*(.4+.6*r.random())])
    u=np.linspace(-1,1,w); sh=(1-.45*u**2)[None,:,None]
    c[:,x:x+w]=(col*sh)[:, :S-x]; h[:,x:x+w]=(1-u**2)[None,:][:, :S-x]
    for q in r.integers(20,480,2): c[q:q+5,x+2:min(S,x+w-2)]=np.clip(col*2.2,0,1)
    x+=w
add(c,.6,h,3)
while len(L)<20: L.append(L[0])
cols=4; rows=5
A=np.zeros((S*rows,S*cols,4)); B=np.zeros((S*rows,S*cols,4))
for n,(c,ro,nn,h) in enumerate(L):
    y,x=n//cols*S,n%cols*S; A[y:y+S,x:x+S,:3]=c; A[y:y+S,x:x+S,3]=ro
    B[y:y+S,x:x+S,0]=nn[:,:,0]*.5+.5; B[y:y+S,x:x+S,1]=nn[:,:,1]*.5+.5; B[y:y+S,x:x+S,2]=h; B[y:y+S,x:x+S,3]=1
Image.fromarray((A*255).astype(np.uint8)).save('textures/surfaces.png'); Image.fromarray((B[:,:,:3]*255).astype(np.uint8)).save('textures/surfaces_n.png')
def half(a): return a.reshape(256,2,256,2).mean((1,3))
N=np.dstack([half(noise(1.7,2,60,seed=30)),half(noise(1.3,5,120,seed=31)),half(noise(.8,14,200,seed=32)),half(noise(2.1,1,12,seed=33))])
Image.fromarray((N*255).astype(np.uint8)).save('textures/noise.png')
q=np.mgrid[0:256,0:256]/255*2-1; d=np.hypot(q[0],q[1]); n=half(noise(1.8,2,60,seed=34)); a=np.clip(ss(1,.15,d+(n-.5)*.9)*ss(1,.8,d),0,1)
Image.fromarray((np.dstack([np.clip(.5+(n-.5)*1.4-q[0]*.18,0,1)]*3+[a])*255).astype(np.uint8)).save('textures/puff.png')
