"""Synthesises every sound effect as 22 kHz mono WAV."""
import numpy as np, wave
R=22050; r=np.random.default_rng(5)
def filt(x,lo,hi,loop=True):
    f=np.fft.rfft(x); k=np.fft.rfftfreq(len(x),1/R); g=1/(1+(k/hi)**4)*(1-1/(1+(k/max(lo,1))**4)); return np.fft.irfft(f*g,len(x))
def n(s): return r.normal(size=int(s*R))
def t(s): return np.arange(int(s*R))/R
def norm(x,p=.8): return x/np.max(np.abs(x))*p
def save(name,x,p=.8):
    x=(norm(x,p)*32767).astype('<i2')
    with wave.open(f'audio/{name}.wav','wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(x.tobytes())
def env(d,a,s): q=t(s); return np.minimum(q/a,1)*np.exp(-q/d)
def put(buf,x,at):
    i=int(at*R); 
    for k in range(0,len(x)): buf[(i+k)%len(buf)]+=x[k]
# fire: low roar, flutter, crackles
s=6.; b=filt(n(s),25,170); fl=1+.45*norm(filt(n(s),.5,5),1); x=norm(b*fl,1)*.8+norm(filt(n(s),300,1500)*fl,1)*.16
c=np.zeros_like(x)
for _ in range(150):
    d=r.uniform(.002,.014); y=filt(np.pad(n(.05),(0,0)),900,r.uniform(2500,7000))*env(d,.0004,.05); put(c,norm(y,1)*r.uniform(.05,1)**2*.9,r.uniform(0,s))
save('fire',x+c)
s=3.; save('water',filt(n(s),500,5200)*(1+.12*norm(filt(n(s),2,14),1))+filt(n(s),60,240)*1.6,.7)
save('steam',filt(n(3.),2600,8500)*(1+.3*norm(filt(n(3.),1,8),1)),.6)
save('rain',filt(n(5.),900,7000)+.5*filt(n(5.),150,500),.5)
# breathing apparatus: draw, click, long exhale
s=4.; q=t(s); i=filt(n(s),500,1900)*np.clip(np.sin(np.pi*np.clip((q-.1)/1.2,0,1)),0,1)**.7; e=filt(n(s),160,750)*np.clip(np.sin(np.pi*np.clip((q-1.65)/1.9,0,1)),0,1)**.8
x=norm(i,1)*.55+norm(e,1)*.8+norm(np.sin(2*np.pi*95*q)*i,1)*.1; put(x,norm(filt(n(.03),1200,5000)*env(.004,.0005,.03),1)*.35,1.42); save('breath',x,.6)
# impacts
def thud(f,d,s=.5): q=t(s); return np.sin(2*np.pi*(f*q+f*.02*(1-np.exp(-q*30))))*np.exp(-q/d)
save('wood_hit',thud(120,.07)+.6*thud(210,.04)+norm(filt(n(.5),300,3500),1)*env(.03,.0008,.5)*1.1)
x=np.zeros(int(1.1*R)); put(x,thud(85,.12)*1.2,0)
for _ in range(26): put(x,norm(filt(n(.09),500,r.uniform(1800,6000)),1)*env(r.uniform(.006,.03),.0005,.09)*r.uniform(.2,1),r.uniform(0,.55)**1.4)
save('wood_break',x)
x=np.zeros(int(1.6*R)); put(x,norm(filt(n(.3),1500,9000),1)*env(.05,.0006,.3)*1.2,0)
for _ in range(60):
    f=r.uniform(2300,8600); q=t(.3); put(x[:],np.sin(2*np.pi*f*q)*np.exp(-q/r.uniform(.01,.07))*r.uniform(.05,.4),r.uniform(0,1.2)**1.3)
save('glass',x)
s=1.0; q=t(s); cr=np.sin(2*np.pi*np.cumsum(180+70*np.sin(q*5)+40*norm(filt(n(s),2,20),1))/R); x=np.sign(cr)*.12*np.sin(np.pi*q/s)**2; x=filt(x,250,2600); put(x,norm(filt(n(.08),400,3000),1)*env(.012,.0006,.08)*.5,.0); put(x,thud(140,.04,.2)*.3,.8); save('door',x,.6)
x=np.zeros(int(.5*R)); [put(x,(norm(filt(n(.08),500,3800),1)*env(.012,.0005,.08)+thud(170,.02,.08)*.6),a) for a in(.0,.13,.25)]; save('door_locked',x,.6)
s=2.4; q=t(s); x=filt(n(s),90,900)*(.5+.5*np.sign(np.sin(q*2*np.pi*13)))*np.minimum(1,(s-q)*3); put(x,thud(70,.1)*2.5*np.max(np.abs(x)),2.0-.05); save('garage',x,.6)
for k in range(4): save(f'step{k}',thud(r.uniform(70,95),.035,.2)+norm(filt(n(.2),200,1800),1)*env(.022,.002,.2)*.55,.5)
save('boom',np.pad(thud(38,.55,2.5)*1.3,(0,0))+norm(filt(n(2.5),20,260),1)*env(.5,.003,2.5)+norm(filt(n(2.5),300,3000),1)*env(.12,.001,2.5)*.6,.95)
save('whoosh',filt(n(1.8),40,700)*np.sin(np.pi*np.clip(t(1.8)/1.8,0,1))**1.5,.85)
# radio, alarms
q=t(.32); x=np.where(q<.09,np.sin(2*np.pi*1180*q),np.where((q>.12)&(q<.2),np.sin(2*np.pi*1560*q),0))*.5+filt(n(.32),900,3200)*.6*(q>.2); save('radio',x,.4)
x=np.zeros(int(2.0*R)); 
for a in(0,.55,1.1): q=t(.4); put(x,(np.sign(np.sin(2*np.pi*3100*q))*.6)*np.minimum(1,np.minimum(q*200,(.4-q)*200)),a)
save('smoke_alarm',filt(x,1500,6000),.35)
q=t(1.); save('low_air',np.sign(np.sin(2*np.pi*(1000+500*(np.sin(2*np.pi*13*q)>0))*q))*(np.sin(2*np.pi*13*q)*.5+.5)*.5,.35)
s=8.; q=t(s); f=700+420*np.sin(2*np.pi*q/4-np.pi/2); x=np.sin(2*np.pi*np.cumsum(f)/R); x=x+.35*np.sign(x); save('siren',filt(x,300,2200),.6)
s=2.; q=t(s); f0=24; x=sum(np.sin(2*np.pi*f0*k*q+k)*(1/k**.8) for k in range(1,14))*(1+.12*np.sin(2*np.pi*6*q)); save('engine',x+norm(filt(n(s),60,600),1)*1.0,.6)
def cough(p):
    x=np.zeros(int(1.6*R))
    for a in(0,.34,.62):
        s=.28; q=t(s); src=np.sign(np.sin(2*np.pi*np.cumsum(p*(1.2-q))/R))*.35+n(s)*.6; put(x,(filt(src,350,1100)+.6*filt(src,1300,2700))*env(.07,.008,s)*r.uniform(.7,1),a)
    return x
save('cough',cough(170),.7); save('cough_child',cough(330),.6)
def ding(fs,s=.7): q=t(s); return sum(np.sin(2*np.pi*f*q)*np.exp(-q/.16) for f in fs)
x=np.zeros(int(1.2*R)); put(x,ding([660,990]),0); put(x,ding([880,1320]),.16); save('good',x,.4)
save('click',norm(filt(n(.05),1200,5000),1)*env(.006,.0004,.05),.4); save('valve',filt(n(.7),700,3000)*(np.sin(2*np.pi*9*t(.7))**2),.5)
# evacuation tones: three long blasts of the engine's air horn
def blast(s=.95):
    q=t(s)
    sw=np.minimum(q/.05,1)*np.minimum((s-q)/.09,1).clip(0,1)        # hard on, hard off
    a=sum(np.sin(2*np.pi*310*k*q+k*.7)/k**.75 for k in range(1,11))  # the two horns of a real rig
    b=sum(np.sin(2*np.pi*415*k*q+k*.3)/k**.75 for k in range(1,9))
    growl=1+.06*np.sin(2*np.pi*7.5*q)
    return filt((a+.85*b)*growl,120,3400)*sw
x=np.zeros(int(4.1*R))
for i,at in enumerate((0,1.3,2.6)): put(x,blast(),at)
save('evac',x,.72)
