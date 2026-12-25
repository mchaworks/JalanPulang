#!/usr/bin/env python3
# Membuat semua suara (loop mulus) ke audio/*.ogg. Butuh numpy + ffmpeg.
import numpy as np, subprocess
SR=32000; R=np.random.default_rng(7)

def shaped(n,curve):  # noise periodik dengan spektrum sesuai kurva
    f=np.fft.rfftfreq(n,1/SR); s=curve(np.maximum(f,1.0))*np.exp(1j*R.uniform(0,2*np.pi,len(f)))
    s[0]=0; x=np.fft.irfft(s,n); return x/np.abs(x).std()
def band(n,lo,hi,tilt=0.0): return shaped(n,lambda f:(f/1000)**tilt/(1+(lo/f)**4)/(1+(f/hi)**4))
def swell(n,rate,depth):  # naik turun pelan, ikut melingkar
    f=np.fft.rfftfreq(n,1/SR); s=np.exp(-(f/rate)**2)*np.exp(1j*R.uniform(0,2*np.pi,len(f))); s[0]=0
    x=np.fft.irfft(s,n); x/=np.abs(x).max(); return np.maximum(0,1+depth*x)
def put(buf,at,sig,pan=0.5,gain=1.0):  # tempel kejadian, membungkus di ujung loop
    i=(np.arange(len(sig))+int(at*SR))%buf.shape[1]
    np.add.at(buf[0],i,sig*gain*np.sqrt(1-pan)); np.add.at(buf[1],i,sig*gain*np.sqrt(pan))
def env(n,a=0.1,p=1.0): t=np.linspace(0,1,n); return np.minimum(1,t/a)*(1-t)**p
def tone(freqs,harm=(1,.25,.08)):
    ph=2*np.pi*np.cumsum(freqs)/SR; return sum(a*np.sin(ph*(k+1)) for k,a in enumerate(harm))
def ping(f,dec,dur): t=np.arange(int(dur*SR))/SR; return np.sin(2*np.pi*f*t)*np.exp(-t*dec)*np.minimum(1,t*2000)
def save(name,buf,peak=0.7):
    buf=np.atleast_2d(buf); buf=buf/np.abs(buf).max()*peak
    pcm=(buf.T*32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(SR),'-ac',str(buf.shape[0]),'-i','-','-c:a','libvorbis','-q:a','4',f'audio/{name}.ogg'],input=pcm,check=True)
def stereo(fn): return np.stack([fn(),fn()])

def birds(buf,count,far=0.0):
    L=buf.shape[1]/SR
    for _ in range(count):
        kind=R.integers(4); base=R.uniform(2200,4800); pan=R.uniform(.1,.9); g=R.uniform(.15,1)*(1-far)
        t0=R.uniform(0,L); gap=R.uniform(.09,.2); note=R.uniform(.05,.13)
        for k in range(R.integers(2,9)):
            n=int(note*SR); u=np.linspace(0,1,n)
            if kind==0: f=base*(1+.35*u)          # siulan naik
            elif kind==1: f=base*(1.3-.5*u**.5)   # cicit turun
            elif kind==2: f=base*(1+.12*np.sin(2*np.pi*R.uniform(3,6)*u))  # getar
            else: f=base*.45*(1+.08*np.sin(np.pi*u))  # tekukur
            s=tone(f)*env(n,.25,.8); t=t0+k*gap*(1+R.uniform(-.15,.15))
            for d,a in ((0,1),(.07,.18),(.16,.08)): put(buf,t+d,s,pan,g*a)  # pantulan

N=SR*24
save('angin',stereo(lambda:band(N,60,500,-.6)*swell(N,.25,.7)+.35*band(N,300,1400)*swell(N,.5,.9)**2+.08*band(N,2500,7000)*swell(N,.8,.8)),0.6)
b=stereo(lambda:band(N,200,3000,-.5)*.006); birds(b,26); save('burung',b)
b=stereo(lambda:band(N,100,900,-.7)*swell(N,.2,.5)*.05+band(N,2500,8000)*swell(N,1.5,.8)*.012); birds(b,16,.4); save('hutan',b,0.6)
b=stereo(lambda:band(N,80,600,-.5)*.004)
for c in range(9):  # tiap jangkrik punya nada dan ritme sendiri
    f=R.uniform(3600,5200); per=24/round(24/R.uniform(.45,1.1)); pan=R.uniform(0,1); g=R.uniform(.05,.4); t0=R.uniform(0,per)
    pulse=ping(f,220,.022)+.2*ping(f*2.01,300,.022)
    for k in range(round(24/per)):
        for j in range(int(3+c%3)): put(b,t0+k*per+j*.024,pulse,pan,g)
save('jangkrik',b,0.45)
b=stereo(lambda:band(N,80,700,-.6)*swell(N,.6,.6)*.05)
for _ in range(150):  # riak kecil dan cemplung di tepi danau
    t=R.uniform(0,24); pan=R.uniform(0,1); g=R.uniform(.05,.4)
    m=int(R.uniform(.15,.5)*SR); put(b,t,band(m,250,2200,-.3)*env(m,.4,2),pan,g*.25)
    for k in range(R.integers(1,5)): put(b,t+R.uniform(0,.25),ping(R.uniform(450,1500),R.uniform(30,70),.09),pan,g*.3)
save('danau',b,0.55)
def surf():
    buf=np.zeros((2,N))
    low=stereo(lambda:band(N,40,400,-.8)); mid=stereo(lambda:band(N,200,2500,-.4)); hiss=stereo(lambda:band(N,1500,9000,-.2))
    t=np.arange(N)/SR
    for k,off in enumerate((0,7.6,15.9)):  # tiga ombak: datang, pecah, surut
        d=(t-off)%24
        rise=np.where(d<3,(d/3)**3,np.exp(-(d-3)/1.3)); crash=np.where(d<2.7,0,np.minimum(1,(d-2.7)/.25)*np.exp(-np.maximum(0,d-3)/1.6))
        back=np.where(d<4,0,np.minimum(1,(d-4)/1.5)*np.exp(-np.maximum(0,d-5.5)/1.4))
        buf+=low*rise*.8+mid*crash*.9+hiss*(crash*.35+back*.3)
    return buf+low*.15
save('ombak',surf(),0.75)
def rain():
    buf=stereo(lambda:band(N,400,7000,-.35)*swell(N,.3,.25)*.12+band(N,100,600)*.05)
    for _ in range(5000): put(buf,R.uniform(0,24),ping(R.uniform(1200,6000),R.uniform(300,900),.012),R.uniform(0,1),R.uniform(0,1)**3)
    return buf
save('hujan',rain(),0.55)
b=stereo(lambda:band(N,60,350,-.5)*swell(N,.7,.8)*.08+band(N,20,120)*.05)
for _ in range(420):  # gemeretak kayu
    m=int(R.uniform(.002,.012)*SR); put(b,R.uniform(0,24),band(m*4,800,8000)[:m]*env(m,.02,3),R.uniform(.35,.65),R.uniform(0,1)**4*.5)
save('unggun',b,0.6)
b=stereo(lambda:band(N,50,350,-.8)*swell(N,.15,.4)*.12+band(N,300,1200)*swell(N,3,.9)*.025)
for _ in range(4):  # klakson dan motor lewat di kejauhan
    t=R.uniform(0,24); pan=R.uniform(0,1); m=int(.35*SR); put(b,t,(tone(np.full(m,415.))+tone(np.full(m,523.)))*env(m,.05,.3),pan,.03)
    m=4*SR; u=np.linspace(-1,1,m); put(b,t+5,tone(62-6*np.tanh(u*4),(1,.6,.4,.3,.2))*np.exp(-u*u*5),pan,.07)
birds(b,6,.6); save('kota',b,0.5)

def engine(name,rpm,secs):  # silinder tunggal 4 tak: satu ledakan tiap dua putaran
    count=round(rpm/120*secs); n=int(secs*SR); period=n/count
    hit=np.zeros(n); tick=np.zeros(n)
    for k in range(count):
        at=int((k+R.normal(0,.012))*period)%n; a=1+R.normal(0,.09)
        hit[at]+=a; tick[(at+int(period*.5))%n]+=R.uniform(.5,1); tick[(at+int(period*.78))%n]+=R.uniform(.3,.8)
    t=np.arange(int(.12*SR))/SR
    body=sum(a*np.sin(2*np.pi*f*t+p)*np.exp(-t*d) for f,a,d,p in ((82,1,38,0),(165,.8,55,1),(310,.5,80,2),(640,.28,130,0),(1250,.14,220,1),(2600,.05,400,0)))
    body+=R.normal(0,1,len(t))*np.exp(-t*140)*.35
    click=R.normal(0,1,int(.006*SR))*np.exp(-np.arange(int(.006*SR))/SR*900)
    conv=lambda x,h:np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(h,n),n)
    x=conv(hit,body); x=np.tanh(x/np.abs(x).std()*.7)
    gate=conv(hit,np.exp(-t*70)); gate/=gate.max()
    x+=band(n,300,3500,-.5)*gate*.12+conv(tick,click)*.05+band(n,1500,6000)*.015*(rpm/4000)
    save(name,x,0.7)
engine('motor',1300,6); engine('motor_mid',4000,4); engine('motor_high',7500,4)
