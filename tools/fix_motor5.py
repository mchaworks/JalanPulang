# Fix 5: tangki bersudut (crease, dua warna, grip lutut, tutup aviasi) + side panel senada
import os
here=os.path.dirname(os.path.abspath(__file__));S=open(here+'/fix_motor.py').read()
exec(S[:S.index('F=V(0,0,.55)')].replace("sys.exit('sudah')","None"))
if J['asset']['extras'].get('fix5'): sys.exit('sudah')
drop('badan',0,lambda h,k,a,b,m: h=='393b3e' or (a[1]>1.06 and abs(m[0])<.05 and .25<m[2]<.35) or (abs(m[0])>.18 and .9<m[1]<1 and .3<m[2]<.38 and max(b-a)<.07))
drop('badan',0,lambda h,k,a,b,m: h in('19191b','b08d45') and a[2]>-.45 and b[2]<-.04 and a[1]>.55 and b[1]<.8)
GREY=mat('45484d',.5,.38);BK=mat('18181a',.4,.3);GOLD=mat('d49a1c',1,.3);RUB=mat('0c0c0d',0,.9);CH=mat('c9ced3',1,.2);out=prims('badan')
def panel(G,m,ref):
    g=np.array(G,float);r,c,_=g.shape;v=g.reshape(-1,3);nm=np.zeros_like(v);ix=[]
    for y in range(r-1):
        for x in range(c-1):
            a=y*c+x
            for t in ((a,a+1,a+c),(a+1,a+c+1,a+c)):
                p=v[list(t)];fn=np.cross(p[1]-p[0],p[2]-p[0])
                if np.linalg.norm(fn)<1e-10: continue
                if fn@(p.mean(0)-ref(p.mean(0)))<0: t=t[::-1];fn=-fn
                ix+=t
                for i in t: nm[i]+=fn
    nm/=np.linalg.norm(nm,axis=1,keepdims=True)+1e-12
    out.append({'attributes':{'POSITION':add(v.astype('f4'),'VEC3',5126),'NORMAL':add(nm.astype('f4'),'VEC3',5126)},'indices':add(np.array(ix,'u4'),'SCALAR',5125),'material':m})
# z, y_bawah, (x,y) sisi bawah, crease, bahu, atas, y_tengah
T=[(-.06,.845,.055,.855,.088,.882,.07,.906,.03,.918,.922),(.05,.835,.09,.85,.142,.902,.11,.956,.04,.976,.98),(.18,.825,.12,.85,.19,.938,.145,1.022,.055,1.05,1.054),
   (.32,.83,.135,.865,.21,.962,.165,1.056,.065,1.09,1.096),(.43,.85,.128,.882,.192,.966,.152,1.048,.058,1.078,1.082),(.50,.895,.075,.915,.11,.968,.09,1.008,.038,1.03,1.035)]
S_=spl(T,7)
def prof(q,s): return [V(0,q[1],q[0])]+[V(s*q[i],q[i+1],q[0]) for i in (2,4,6,8)]+[V(0,q[10],q[0])]
axis=lambda p:V(0,.95,p[2])
for s in (-1,1):
    for j,m in enumerate((BK,GREY,GREY,GREY,BK)): panel([[prof(q,s)[j],prof(q,s)[j+1]] for q in S_],m,axis)
    for j,r,m in ((2,.0035,GOLD),(4,.0028,GOLD),(3,.0016,BK),(1,.0025,BK)): tube([prof(q,s*1.006)[j] for q in S_],r,m)
    for k,z_ in ((0,T[0][0]-.001),(-1,T[-1][0]+.001)):
        pr=prof(S_[k],s);c=V(0,(pr[0][1]+pr[-1][1])/2,S_[k][0])
        panel([[c]*6,pr],GREY,lambda p,k=k:p-V(0,0,1 if k else -1))
    def at(z,u,off):  # titik di permukaan antara sisi bawah (u=0), crease (1), bahu (2)
        q=np.array([np.interp(z,S_[:,0],S_[:,i]) for i in range(11)]);pr=prof(q,s);j=1 if u<1 else 2
        return pr[j]+(pr[j+1]-pr[j])*(u-(j-1))+V(s*off,0,0)
    # grip lutut karet bergaris
    zs=np.linspace(.03,.23,14)
    panel([[at(z,u,.01) for u in (.3,.65,1.0)] for z in zs],RUB,axis);panel([[at(z,u,.01) for u in (1.0,1.35,1.6)] for z in zs],RUB,axis)
    for u in (.45,.7,.95,1.2,1.45): tube([at(z,u,.012) for z in zs[1:-1]],.0032,RUB)
    e=at(.355,1.38,.004);cyl(e,(1,0,0),.036,.008,GOLD);cyl(e+V(s*.006,0,0),(1,0,0),.027,.008,BK);torus(e+V(s*.01,0,0),(1,0,0),.015,.0035,CH)
# tutup bensin aviasi
c=V(0,1.094,.31);cyl(c,(0,1,0),.05,.014,CH);cyl(c+V(0,.01,0),(0,1,0),.032,.008,BK);cyl(c+V(0,.016,0),(0,1,0),.012,.008,CH)
for t in np.linspace(0,2*np.pi,7)[:-1]: cyl(c+V(.042*np.cos(t),.009,.042*np.sin(t)),(0,1,0),.0045,.006,BK,8)
# side panel senada tangki
O=[(-.40,.792),(-.23,.815),(-.05,.83),(-.085,.70),(-.19,.585),(-.29,.60),(-.40,.792)];mid=V(0,.73,-.21)
for s in (-1,1):
    ring=[V(0,y,z) for z,y in O]
    def lv(x,k): return [V(s*x,0,0)+mid+(p-mid)*k for p in ring]
    ref=lambda p,s=s:V(0,p[1],p[2])
    panel([lv(.142,1),lv(.158,.96),lv(.166,.82),lv(.166,.01)],GREY,ref)
    tube(lv(.169,.8),.0028,GOLD)
    for i in range(3): tube([V(s*.168,.665+i*.028,-.2),V(s*.168,.69+i*.028,-.125)],.006,BK)
J['asset']['extras']['fix5']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
