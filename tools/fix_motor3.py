# Fix 3: bodi lebih berisi (tangki, jok quilted, mesin, shock emas, knalpot megaphone, buntut)
import os
here=os.path.dirname(os.path.abspath(__file__));S=open(here+'/fix_motor.py').read()
exec(S[:S.index('F=V(0,0,.55)')].replace("sys.exit('sudah')","None"))
if J['asset']['extras'].get('fix3'): sys.exit('sudah')
drop('badan',0,lambda h,k,a,b,m: a[2]>-.06 and b[2]<.56 and a[1]>.795 and b[1]<1.1 and max(-a[0],b[0])<.2)          # tangki lama
drop('badan',0,lambda h,k,a,b,m: h in('5a3923','5a3320','d9b36a') and a[1]>.78 and m[2]<.05)                            # jok lama
drop('badan',0,lambda h,k,a,b,m: h in('141416','18181a') and a[1]>.75 and b[1]<.86 and m[2]<-.15 and b[0]<.12 and b[2]<.01)
drop('badan',0,lambda h,k,a,b,m: h=='c9ced3' and a[1]>.79 and b[1]<.86 and a[2]<-.5 and b[2]<.01)                       # behel
drop('badan',0,lambda h,k,a,b,m: h=='222a30' and b[2]<-.4 and a[1]>.6)                                                 # spakbor belakang
drop('badan',0,lambda h,k,a,b,m: a[2]<-.95 and b[1]<.8 and abs(m[0])<.12)                                              # pelat lama
drop('badan',0,lambda h,k,a,b,m: h!='55575b' and abs(m[0])>.09 and -.75<m[2]<-.45 and .36<m[1]<.81 and b[2]-a[2]<.3)    # shock lama
drop('badan',0,lambda h,k,a,b,m: m[0]>.16 and m[2]<-.46 and .28<m[1]<.56 and b[1]<.58)                                  # muffler lama
TANK=mat('393b3e',.45,.45);SEAT=mat('141414',0,.65);STITCH=mat('3a3a3c',0,.6);BK=mat('18181a',.4,.3);DRK=mat('2a2c30',.8,.45)
ALU=mat('a9adb3',1,.35);CH=mat('c9ced3',1,.18);GOLD=mat('d49a1c',1,.3);BLACK=mat('08080a',0,.9);out=prims('badan')
# tangki
loft([(-.05,.868,.07,.03),(.03,.888,.125,.07),(.14,.915,.172,.11),(.28,.938,.19,.135),(.38,.942,.182,.132),(.45,.938,.14,.11),(.495,.93,.08,.065)],TANK,.72)
cyl((0,1.074,.3),(0,1,0),.042,.016,CH);cyl((0,1.085,.3),(0,1,0),.026,.008,BK)
for s in (-1,1):
    cyl((s*.188,.952,.34),(1,0,0),.026,.01,CH);cyl((s*.194,.952,.34),(1,0,0),.016,.006,BK)
# jok tebal quilted
T=[(-.66,.852,.09,.03),(-.6,.858,.13,.052),(-.35,.858,.137,.056),(-.15,.862,.132,.06),(-.05,.875,.105,.048),(0,.89,.06,.02)]
loft(T,SEAT,.6);P_=spl(T,12)
def top(x,z):
    y,w,h=[np.interp(z,P_[:,0],P_[:,i]) for i in (1,2,3)];return y+h*max(0,1-abs(x/w)**(2/.6))**.3+.001,w
for d_ in (-1,1):
    for c0 in np.arange(-.75,.1,.065):
        pts=[V(x,top(x,c0+d_*x*.75+.0)[0],c0+d_*x*.75) for x in np.linspace(-.13,.13,27) if -.63<c0+d_*x*.75<-.04 and abs(x)<top(x,c0+d_*x*.75)[1]*.93]
        if len(pts)>2: tube(pts,.0028,STITCH)
loft([(-.66,.806,.085,.022),(-.35,.805,.115,.028),(-.02,.82,.11,.03)],BK,.6)
# mesin gemuk
ax=U(V(0,1,.26));e2=V(0,-ax[2],ax[1])
for i in range(9):
    o=V(0,.49+i*.025,.093+i*.0065)
    loft_ring=[o+.122*np.sign(np.cos(t))*abs(np.cos(t))**.55*V(1,0,0)+.104*np.sign(np.sin(t))*abs(np.sin(t))**.55*e2 for t in np.linspace(0,2*np.pi,41)]
    tube(loft_ring,.0055,DRK if i%3 else ALU)
loft([(.07,.738,.07,.028),(.13,.748,.085,.032),(.2,.742,.065,.025)],DRK,.6)
for s in (-1,1):
    cyl((s*.135,.40,-.045),(1,0,0),.118,.055,DRK,40);torus((s*.165,.40,-.045),(1,0,0),.092,.006,ALU)
    cyl((s*.168,.40,-.045),(1,0,0),.045,.016,BK)
loft([(-.25,.62,.07,.06),(-.19,.63,.115,.11),(-.06,.62,.115,.1),(-.02,.6,.08,.06)],BK,.55)   # boks filter/aki
loft([(-.12,.285,.08,.03),(.02,.275,.11,.04),(.17,.29,.08,.03)],DRK,.6)                        # bak bawah
# shock emas
for s in (-1,1):
    t0,t1=V(s*.138,.79,-.47),V(s*.138,.40,-.68);d_=U(t1-t0);L_=np.linalg.norm(t1-t0)
    _,e,f=basis(d_)
    tube([t0,t0+d_*L_*.4],.03,GOLD);tube([t0+d_*L_*.4,t1],.015,CH)
    tube([t0+d_*(L_*(.2+.7*q))+.038*(np.cos(q*56)*e+np.sin(q*56)*f) for q in np.linspace(0,1,150)],.0085,GOLD)
    for k in (.18,.91): cyl(t0+d_*L_*k,d_,.047,.014,BK)
    o=t0+V(s*.012,-.02,-.052);tube([o,o+d_*.14],.024,GOLD);cyl(o,d_,.026,.012,CH);tube([t0,o],.012,BK)
    for p in (t0,t1): cyl(p,(1,0,0),.026,.05,CH)
    tube([V(s*.06,.8,-.47),t0],.016,BK);tube([V(s*.1,.378,-.68),t1],.015,BK)
# knalpot megaphone
m0,m1=V(.2,.33,-.45),V(.25,.45,-.86);d_=U(m1-m0)
tube([m0,m0+d_*.09],.033,DRK)
mesh([[m0+d_*(np.linalg.norm(m1-m0)*k)+r*(np.cos(t)*basis(d_)[1]+np.sin(t)*basis(d_)[2]) for t in np.linspace(0,2*np.pi,33)[:-1]] for k,r in ((.16,.033),(.3,.048),(.97,.066),(1,.062),(1,.042),(.9,.04))],mat('777b82',1,.22))
cyl(m0+d_*.39,d_,.038,.004,BLACK);torus(m1-d_*.01,d_,.064,.006,CH);torus(m0+d_*.17,d_,.038,.006,BK)
tube([V(.12,.5,-.5),m0+d_*.2],.012,BK)
# buntut ringkas + dudukan pelat
mesh([[V(x*.09,.375+(.43-.03*x*x)*np.sin(a),-.68+(.43-.03*x*x)*np.cos(a)) for x in np.linspace(-1,1,9)] for a in np.linspace(1.22,1.98,14)],BK)
tube([V(0,.77,-.85),V(0,.75,-.95),V(0,.7,-1.035)],.017,BK)
for z_,m_,w,y0,y1 in ((-1.045,BK,.105,.6,.71),(-1.052,BLACK,.093,.61,.7)):
    mesh([[V(x,y,z_-(y1-y)*.3) for x in np.linspace(-w,w,3)] for y in (y0,y1)],m_)
for s in (-1,1): cyl((s*.075,.685,-1.06),(0,0,1),.008,.006,CH,6)
J['asset']['extras']['fix3']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
