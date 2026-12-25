#!/usr/bin/env python3
# Suara tambahan Phase I (warung, mobil, kodok, ayam pagi). Jalankan dari folder proyek.
import pathlib
exec(pathlib.Path('tools/suara.py').read_text().split('\nN=SR*24')[0])
N=SR*16

def babble(buf,count):  # gumam obrolan: suku kata bersuara, tanpa kata
    for _ in range(count):
        f0=R.uniform(110,240); pan=R.uniform(.25,.75); t=R.uniform(0,16); g=R.uniform(.25,.7)
        for k in range(R.integers(3,9)):
            m=int(R.uniform(.09,.2)*SR); u=np.linspace(0,1,m)
            f=f0*(1+R.uniform(-.12,.12)+.08*np.sin(np.pi*u))
            formant=R.uniform(450,900)
            h=[np.exp(-((f0*(j+1)-formant)/260)**2)+.12/(j+1) for j in range(10)]
            put(buf,t,tone(f,h)*np.sin(np.pi*u)**1.5,pan,g*.05); t+=m/SR+R.uniform(.01,.07)

b=stereo(lambda:band(N,100,700,-.6)*.004)
babble(b,22)
for _ in range(26):  # denting gelas dan sendok
    t=R.uniform(0,16); pan=R.uniform(.2,.8); f=R.uniform(2200,4200); g=R.uniform(.02,.09)
    for k in range(R.integers(1,4)): put(b,t+k*R.uniform(.09,.16),ping(f,38,.14)+.5*ping(f*2.76,60,.14),pan,g)
save('warung',b,0.5)

n=SR*4; u=np.arange(n)/n  # mesin mobil: 4 silinder, halus, gemuruh ban
hum=sum(a*np.sin(2*np.pi*f*4*u+p) for f,a,p in ((52,1,0),(104,.6,1),(156,.3,2),(208,.15,3)))
car=stereo(lambda:hum*(1+.12*np.sin(2*np.pi*13*4*u))*.5+band(n,120,1400,-.7)*.22)
save('mobil',car,0.6)

b=stereo(lambda:band(N,100,600,-.5)*.003)
for c in range(5):  # kodok: tiap ekor punya nada dan jeda sendiri
    f=R.uniform(480,1100); pan=R.uniform(0,1); g=R.uniform(.08,.35); t=R.uniform(0,2)
    while t<16:
        m=int(R.uniform(.12,.28)*SR); s=np.arange(m)/SR
        croak=tone(np.full(m,f),(1,.6,.35,.2))*(.55+.45*np.sin(2*np.pi*R.uniform(28,45)*s))*np.sin(np.pi*np.linspace(0,1,m))
        for k in range(R.integers(1,4)): put(b,t+k*.33,croak,pan,g)
        t+=R.uniform(1.6,4.5)
save('kodok',b,0.45)

N=SR*24; b=stereo(lambda:band(N,200,2500,-.6)*.003)
for t0,f0,pan,g in ((2.0,620,.2,.5),(9.5,540,.8,.25),(17.0,690,.55,.12)):  # ayam berkokok, dekat sampai jauh
    for off,dur,a,c in ((0,.16,1.0,1.05),(.22,.14,1.15,1.2),(.4,.2,1.3,1.35),(.66,.75,1.45,.95)):
        m=int(dur*SR); u=np.linspace(0,1,m)
        f=f0*(a+(c-a)*u)*(1+.02*np.sin(2*np.pi*32*u*dur))
        put(b,t0+off,tone(f,(.7,1,.7,.35,.2))*np.sin(np.pi*u)**.6,pan,g*.3)
birds(b,7,.3)
save('pagi',b,0.45)
