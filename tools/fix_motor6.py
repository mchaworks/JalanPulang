# Fix 6: tangki + side cover hitam doff, siluet mengikuti foto referensi
import os
here=os.path.dirname(os.path.abspath(__file__));S5=open(here+'/fix_motor5.py').read()
exec(S5[:S5.index('# z, y_bawah')])
DOFF=mat('1c1d1f',.15,.72);DOFF2=mat('141416',.1,.8);SIL=mat('c9ced3',1,.3)
# z, y_bawah, y_atas, setengah lebar
T=[(-.085,.862,.918,.085),(.02,.838,.958,.13),(.13,.818,1.028,.175),(.25,.815,1.088,.202),(.36,.828,1.104,.205),(.44,.855,1.083,.18),(.495,.895,1.035,.125),(.518,.935,.995,.06)]
S_=spl(T,6)
def half(q,s,up):
    z,yb,yt,w=q;yc=yb+(yt-yb)*.42
    p=[(0,yt),(.45,yt-(yt-yc)*.05),(.8,yt-(yt-yc)*.3),(.96,yt-(yt-yc)*.68),(1,yc)] if up else [(1,yc),(.86,yc-(yc-yb)*.55),(.6,yb+(yc-yb)*.1),(.3,yb),(0,yb)]
    return spl([(x*w,y) for x,y in p],4),z
def ring(q,s,up):
    c,z=half(q,s,up);return [V(s*x,y,z) for x,y in c]
axis=lambda p:V(0,.95,p[2])
for s in (-1,1):
    for up,m in ((True,DOFF),(False,DOFF2)):
        panel([ring(q,s,up) for q in S_],m,axis)
        for k,dz in ((0,1),(-1,-1)):
            r_=ring(S_[k],s,up);c=V(0,(S_[k][1]+S_[k][2])/2,S_[k][0]);panel([[c]*len(r_),r_],m,lambda p,dz=dz:p+V(0,0,dz))
    tube([ring(q,s*1.004,True)[-1] for q in S_[2:-4]],.0026,DOFF2)
    q=[np.interp(.375,S_[:,0],S_[:,i]) for i in range(4)];e=ring(q,s,True)[11]
    cyl(e,(1,0,0),.033,.012,SIL);torus(e+V(s*.008,0,0),(1,0,0),.022,.0035,DOFF2)
c=V(0,1.102,.32);cyl(c,(0,1,0),.044,.012,DOFF2);torus(c+V(0,.006,0),(0,1,0),.034,.004,SIL)
# side cover kanan-kiri: baji panjang di bawah jok
def cover(O,xs,m):
    mid=V(0,np.mean([y for z,y in O]),np.mean([z for z,y in O]))
    for s in (-1,1):
        rg=[V(0,y,z) for z,y in O+O[:1]]
        panel([[V(s*x,0,0)+mid+(p-mid)*k for p in rg] for x,k in xs],m,lambda p:V(0,p[1],p[2]))
cover([(.03,.838),(-.12,.828),(-.28,.815),(-.44,.805),(-.37,.73),(-.27,.62),(-.19,.56),(-.11,.60),(-.06,.70),(.0,.775)],[(.142,1),(.162,.97),(.172,.86),(.175,.01)],DOFF)
cover([(-.02,.80),(-.2,.785),(-.34,.775),(-.24,.66),(-.17,.615),(-.09,.70)],[(.17,1),(.183,.93),(.184,.01)],DOFF2)
J['asset']['extras']['fix5']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
