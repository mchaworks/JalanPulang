# Fix: bantalan tangki, sambungan knalpot, head tube, lampu depan LED proyektor, lampu stop teralis
import json,struct,sys,os,numpy as np
here=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,here);from comp import comps
P=sys.argv[1];d=open(P,'rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);B=bytearray(d[28+n:])
if J['asset']['extras'].get('fix1'): sys.exit('sudah')
S=open(here+'/rapiin_motor.py').read()
def cut(a,b): exec(S[S.index(a):S.index(b)],globals())
cut('def get(i)','BLK=mat');cut('def mesh(g,m)','# tangki teardrop: ekornya')
V=lambda *a:np.array(a,float);U=lambda v:v/np.linalg.norm(v)
cut('def basis','# bibir sirip')
def prims(nm): return J['meshes'][next(x for x in J['nodes'] if x.get('name')==nm)['mesh']]['primitives']
def drop(nm,off,cond):
    ps=prims(nm)
    for p in ps[:]:
        v=get(p['attributes']['POSITION']);ix=(get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))).reshape(-1,3);t=v[ix]+off
        c=J['materials'][p['material']]['pbrMetallicRoughness']['baseColorFactor']
        h=''.join('%02x'%round(255*x**(1/2.2)) for x in c[:3]);keep=np.ones(len(ix),bool)
        for k in comps(t):
            q=t[k].reshape(-1,3);a,b=q.min(0),q.max(0)
            if cond(h,len(k),a,b,(a+b)/2): keep[k]=False
        if keep.all(): continue
        if keep.any(): p['indices']=add(ix[keep].ravel().astype('u4'),'SCALAR',5125)
        else: ps.remove(p)
F=V(0,0,.55)
drop('badan',0,lambda h,k,a,b,m: h=='5a3923' and -.05<m[2]<.25 and abs(m[0])>.09 and .8<m[1]<.9)
drop('badan',0,lambda h,k,a,b,m: h=='c9ced3' and k==800 and .2<a[2]<.22 and b[1]<.34)
drop('badan',0,lambda h,k,a,b,m: a[2]<-.85 and b[2]>-.87 and abs(m[0])<.01 and .77<m[1]<.83)
drop('setang',F,lambda h,k,a,b,m: h=='fff2c4' or (k==16 and a[2]>.77) or (k==640 and a[2]>.73))
def M(c,me,ro,em=None):
    i=mat(c,me,ro)
    if em: J['materials'][i]['emissiveFactor']=em
    return i
BK=M('18181a',.4,.25);BLK2=M('08080a',.3,.15);CH=M('c9ced3',1,.2);GL=M('2c3846',.8,.08);HALO=M('f4f7ff',0,.4,[.8,.83,.9]);RED=M('c4140f',.2,.18,[.25,.01,.0]);RED2=M('ff3a22',.1,.3,[.6,.05,.02])
def dome(c,r,depth,m,s=1):
    mesh([[V(*c)+V(r*np.cos(q)*np.cos(t),r*np.cos(q)*np.sin(t),s*depth*np.sin(q)) for t in np.linspace(0,2*np.pi,33)[:-1]] for q in np.linspace(0,np.pi/2,8)],m)
out=prims('badan')
# head tube + gusset rangka
tube([V(0,.815,.588),V(0,1.02,.518)],.038,BK);cyl((0,.815,.588),(0,.205,-.07),.044,.018,CH);
for s in (-1,1):
    tube([V(s*.03,.84,.54),V(0,.855,.578)],.019,BK);tube([V(s*.03,.86,.5),V(0,.93,.548)],.022,BK)
# sambungan heat wrap -> pipa
path=[V(.151,.305,.243),V(.156,.275,.222),V(.164,.247,.175),V(.17,.232,.11)]
tube(spl(path,8),.029,BK)
torus(path[0],path[1]-path[0],.033,.006,CH)
# lampu stop bulat retro teralis
c=V(0,.787,-.892)
cyl(c+V(0,0,.022),(0,0,1),.05,.05,BK);cyl(c,(0,0,1),.068,.022,BK);torus(c+V(0,0,-.012),(0,0,1),.064,.006,BK)
dome(c+V(0,0,-.011),.055,.024,RED,-1);dome(c+V(0,0,-.033),.014,.004,RED2,-1)
for x in (-.036,-.0216,-.0072,.0072,.0216,.036):
    h=(.062**2-x*x)**.5
    tube([c+V(x,y,-.016-.028*max(0,1-(x*x+y*y)/.062**2)**.5) for y in np.linspace(-h,h,13)],.0034,BK)
for s in (-1,1):
    cyl(c+V(s*.052,0,-.022),(0,0,1),.0065,.008,CH,12)
    tube([c+V(s*.025,-.082,-.008),c+V(s*.115,-.082,-.008)],.009,BK)
tube([c+V(-.04,-.082,-.008),c+V(.04,-.082,-.008)],.011,BK);tube([c+V(0,-.082,-.008),c+V(0,-.05,.02),c+V(0,0,.05),V(0,.79,-.82)],.011,BK)
# lampu depan: proyektor 4 lensa + halo
out=prims('setang');c=V(0,.93,.748)-F
cyl(c-V(0,0,.008),(0,0,1),.097,.012,BLK2);torus(c+V(0,0,.004),(0,0,1),.098,.009,BK)
torus(c+V(0,0,.006),(0,0,1),.079,.0065,HALO)
for x,y,r in ((0,.035,.028),(0,-.035,.028),(-.049,0,.018),(.049,0,.018)):
    o=c+V(x,y,-.001);torus(o,(0,0,1),r,.004,CH);dome(o,r-.002,.017,GL)
J['asset']['extras']['fix1']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
