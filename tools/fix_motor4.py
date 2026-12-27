# Fix 4: gerigi nempel ban, lampu stop tak tertusuk, mesin hitam padat
import os
here=os.path.dirname(os.path.abspath(__file__));S=open(here+'/fix_motor.py').read()
exec(S[:S.index('F=V(0,0,.55)')].replace("sys.exit('sudah')","None"))
if J['asset']['extras'].get('fix4'): sys.exit('sudah')
def data(p):
    v=get(p['attributes']['POSITION']);ix=(get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))).reshape(-1,3);return v.copy(),ix
# 1) gerigi ban mengikuti profil ban
n_=0
for w in ('fw','bw'):
    ps=prims(w);verts=np.concatenate([data(p)[0] for p in ps]);
    tire=[]
    for p in ps:
        v,ix=data(p)
        for k in comps(v[ix]):
            a=v[np.unique(ix[k])];r=np.hypot(a[:,1],a[:,2])
            if len(k)>500 and r.max()>.36 and r.min()>.2: tire.append(a)
    a=np.concatenate(tire);r=np.hypot(a[:,1],a[:,2]);ax_=np.abs(a[:,0])
    xs=np.unique(ax_[r>.3].round(3));rs=np.array([r[np.abs(ax_-x)<.0006].max() for x in xs])
    for p in ps:
        v,ix=data(p);ch=False
        for k in comps(v[ix]):
            u=np.unique(ix[k]);q=v[u];r=np.hypot(q[:,1],q[:,2])
            if len(k)!=16 or r.min()<.33: continue
            h=(r-r.min())/(np.ptp(r)+1e-9);x=np.clip(np.abs(q[:,0]),0,xs.max())
            new=np.interp(x,xs,rs)-.006+h*.016;q[:,1:]*=(new/r)[:,None];v[u]=q;ch=True;n_+=1
        if ch: p['attributes']['POSITION']=add(v.astype('f4'),'VEC3',5126)
print('gerigi',n_)
# 2) lampu stop dinaikkan, lengan pelat lewat bawah
drop('badan',0,lambda h,k,a,b,m: h=='18181a' and abs(m[0])<.13 and ((a[2]<-1.0 and b[2]>-.87) or (b[2]>-.83 and a[2]<-.86 and .69<m[1]<.8) or (.69<a[1] and b[1]<.73 and -.92<m[2]<-.88)))
for p in prims('badan'):
    v,ix=data(p);ch=False
    for k in comps(v[ix]):
        u=np.unique(ix[k]);q=v[u];a,b=q.min(0),q.max(0)
        if a[2]>-.96 and b[2]<-.83 and max(-a[0],b[0])<.13 and a[1]>.69 and b[1]<.87: v[u,1]+=.05;ch=True
    if ch: p['attributes']['POSITION']=add(v.astype('f4'),'VEC3',5126)
# 3) mesin lama dibuang
drop('badan',0,lambda h,k,a,b,m: h not in('1a1a1c','8a6a45','6e5236','55575b') and a[2]>-.27 and b[2]<.29 and a[1]>.22 and b[1]<.82 and -.158<m[0]<.175 and max(-a[0],b[0])<.3 and not(h=='c9ced3' and a[1]<.36 and m[2]>.2))
B1=mat('101012',.55,.42);B2=mat('222327',.7,.35);B3=mat('0a0a0b',0,.8);BOLT=mat('6d7076',1,.35);TB=mat('18181a',.4,.3);out=prims('badan')
tube([V(0,.775,-.84),V(0,.748,-.9),V(0,.71,-1.035)],.012,TB);tube([V(0,.79,-.82),V(0,.838,-.86)],.02,TB)
loft([(-.25,.4,.07,.08),(-.18,.41,.115,.135),(.0,.4,.125,.14),(.14,.39,.12,.125),(.22,.38,.075,.085)],B1,.55)   # crankcase
loft([(-.17,.27,.07,.035),(0,.26,.11,.05),(.17,.28,.075,.04)],B2,.5)
loft([(-.2,.51,.075,.05),(-.1,.515,.11,.065),(.12,.5,.11,.06),(.19,.49,.07,.04)],B1,.5)
d_=U(V(0,1,.26));e2=V(0,-d_[2],d_[1]);X=V(1,0,0)
def slab(s,th,w,d,m):
    o=V(0,.48,.09)+d_*s
    ring=lambda k,y:[o+d_*y+X*w*k*np.sign(np.cos(t))*abs(np.cos(t))**.35+e2*d*k*np.sign(np.sin(t))*abs(np.sin(t))**.35 for t in np.linspace(0,2*np.pi,45)[:-1]]
    mesh([ring(.01,-th/2),ring(.95,-th/2),ring(1,0),ring(.95,th/2),ring(.01,th/2)],m)
slab(.12,.25,.108,.1,B3)
for i in range(11): slab(.015+i*.0215,.012,.132,.122,B2 if i%2 else B1)
slab(.27,.05,.115,.112,B1);slab(.31,.035,.085,.09,B2)
loft([(-.27,.64,.07,.09),(-.2,.65,.115,.14),(-.06,.64,.12,.135),(.0,.63,.085,.1)],B1,.45)   # boks filter
for s in (-1,1):
    for y,z,r,h in ((.4,-.05,.128,.055),(.39,.105,.085,.075)):
        c=V(s*.135,y,z);cyl(c,X,r,h,B2,40);cyl(c+V(s*(h/2+.004),0,0),X,r*.62,.014,B1,40)
        for t in np.linspace(.3,.3+2*np.pi,7)[:-1]: cyl(c+V(s*(h/2+.002),r*.82*np.sin(t),r*.82*np.cos(t)),X,.007,.01,BOLT,8)
    tube([V(s*.11,.34,0),V(s*.2,.33,.04)],.014,B1)
cyl((.14,.71,.13),X,.026,.04,B2);cyl((.168,.71,.13),X,.012,.022,BOLT,8)
tube([V(.175,.71,.13),V(.17,.76,.17),V(.08,.8,.22),V(.03,.815,.25)],.008,B3)
cyl((-.165,.63,-.11),X,.062,.09,B3);cyl((-.215,.63,-.11),X,.05,.014,B2);tube([V(-.06,.65,-.02),V(-.13,.63,-.1)],.035,B1)
tube([V(.17,.34,-.04),V(.205,.315,.07),V(.21,.31,.16)],.012,B1);cyl((.228,.31,.17),X,.016,.045,B3)
J['asset']['extras']['fix4']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
