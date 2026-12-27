# Fix 2: pipa knalpot tunggal, baut melayang, braket abu-abu, cincin lampu nyasar
import os
here=os.path.dirname(os.path.abspath(__file__));S=open(here+'/fix_motor.py').read()
exec(S[:S.index('F=V(0,0,.55)')].replace("sys.exit('sudah')","None"))
if J['asset']['extras'].get('fix2'): sys.exit('sudah')
F=V(0,0,.55);gone=[]
def rm(tag,f):
    def g(h,k,a,b,m):
        r=f(h,k,a,b,m)
        if r: gone.append(tag)
        return r
    return g
for p in prims('badan'):
    if J['materials'][p['material']]['pbrMetallicRoughness']['baseColorFactor'][0]>.02: continue
    v=get(p['attributes']['POSITION']);ix=(get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))).reshape(-1,3);t=v[ix];keep=np.ones(len(ix),bool)
    for k in comps(t):
        if len(k)==316 and t[k][:,:,1].max()>.6: keep[k[t[k][:,:,2].min(1)>-.46]]=False;gone.append('pipa lama')
    if not keep.all(): p['indices']=add(ix[keep].ravel().astype('u4'),'SCALAR',5125)
drop('badan',0,rm('sambungan',lambda h,k,a,b,m: h=='18181a' and a[0]>.11 and b[1]<.33 and a[2]>.09))
drop('badan',0,rm('klem',lambda h,k,a,b,m: h=='c9ced3' and a[0]>.1 and b[1]<.34 and a[2]>.1 and b[2]<.29))
drop('badan',0,rm('baut',lambda h,k,a,b,m: h=='c9ced3' and abs(m[0])>.028 and abs(m[0])<.056 and a[1]>.744 and b[1]<.772 and .08<m[2]<.21))
drop('badan',0,rm('braket',lambda h,k,a,b,m: h=='8d9196' and abs(m[0])<.01 and a[2]<-.94 and b[1]<.80))
drop('setang',F,rm('cincin',lambda h,k,a,b,m: h=='c9ced3' and k==800 and a[1]<.8 and b[1]>1.0))
drop('badan',0,rm('flensa',lambda h,k,a,b,m: h=='c9ced3' and k==800 and a[1]>.55 and b[1]<.65 and a[2]>.2))
drop('badan',0,rm('cincin atas',lambda h,k,a,b,m: h=='c9ced3' and k==192 and a[2]>.28 and b[2]<.3 and a[1]>.55))
print({t:gone.count(t) for t in gone})
BK=mat('18181a',.4,.25);CH=mat('c9ced3',1,.2);out=prims('badan')
path=spl([(0,.63,.2),(.07,.6,.235),(.098,.555,.29),(.138,.40,.31),(.152,.30,.24),(.165,.255,.14),(.175,.238,0),(.182,.248,-.2),(.2,.33,-.45)],10)
tube(path,.025,BK);torus(path[40],path[41]-path[39],.033,.006,CH)
tube([V(0,.775,-.862),V(0,.72,-.89),V(0,.652,-.985)],.011,BK)
J['asset']['extras']['fix2']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
