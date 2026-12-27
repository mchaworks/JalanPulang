# Rapikan motor.glb: tangki menyatu ke jok, side cover, dudukan jok, buntut
import json,struct,sys,numpy as np
from comp import comps
P=sys.argv[1];d=open(P,'rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);B=bytearray(d[28+n:])
if J['asset'].get('extras',{}).get('rapi'): sys.exit('sudah dirapikan')
def get(i):
    a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];k=1 if a['type']=='SCALAR' else 3
    t={5126:'f4',5125:'u4',5123:'u2'}[a['componentType']]
    assert v.get('byteStride',0) in (0,k*np.dtype(t).itemsize)
    return np.frombuffer(bytes(B),t,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
def add(a,typ,ct):
    while len(B)%4:B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes});B.extend(a.tobytes())
    x={'bufferView':len(J['bufferViews'])-1,'componentType':ct,'count':len(a),'type':typ}
    if typ=='VEC3':x.update(min=a.min(0).tolist(),max=a.max(0).tolist())
    J['accessors'].append(x);return len(J['accessors'])-1
def mat(c,me,ro):
    J['materials'].append({'name':'rapi_'+c,'doubleSided':True,'pbrMetallicRoughness':{'baseColorFactor':[(int(c[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1],'metallicFactor':me,'roughnessFactor':ro}});return len(J['materials'])-1
BLK=mat('19191b',.35,.28);MATTE=mat('141416',0,.8);LTH=mat('5a3923',0,.8);GLD=mat('b08d45',1,.35);CHR=mat('c9ced3',1,.2)
prims=J['meshes'][next(x for x in J['nodes'] if x.get('name')=='badan')['mesh']]['primitives']
out=[]
for p in prims:
    v=get(p['attributes']['POSITION']);ix=(get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))).reshape(-1,3);t=v[ix]
    c=J['materials'][p['material']]['pbrMetallicRoughness']['baseColorFactor'];red=c[0]>.3 and c[1]<.05
    keep=np.ones(len(ix),bool)
    for k in comps(t):
        q=t[k].reshape(-1,3);a,b=q.min(0),q.max(0);m=(a+b)/2
        tank=a[2]>-.04 and b[2]<.56 and a[1]>.795 and b[1]<1.08 and max(-a[0],b[0])<.2
        pod=c[0]>.3 and c[2]<.15 and m[0]<.02 and -.32<m[2]<-.1 and .58<m[1]<.75 and max(b-a)<.2
        hoop=a[2]>-.70 and b[2]<-.57 and a[1]>.77 and .9<b[1]<.96
        if tank or pod or hoop: keep[k]=False
    if not keep.any(): continue
    u,inv=np.unique(ix[keep],return_inverse=True)
    at={k:add(get(i)[u].copy(),'VEC3',5126) for k,i in p['attributes'].items() if k in('POSITION','NORMAL')}
    out.append({'attributes':at,'indices':add(inv.ravel().astype('u4'),'SCALAR',5125),'material':MATTE if red else p['material']})
def mesh(g,m):
    g=np.array(g,float);g=np.concatenate([g,g[:,:1]],1);r,c,_=g.shape;v=g.reshape(-1,3)
    i=np.array([k for y in range(r-1) for x in range(c-1) for a in [y*c+x] for k in(a,a+1,a+c,a+1,a+c+1,a+c)],'u4')
    ids=np.arange(r*c).reshape(r,c);ids[:,-1]=ids[:,0];ids=ids.ravel();t=v[i].reshape(-1,3,3)
    fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);nm=np.zeros((r*c,3))
    for k in range(3):np.add.at(nm,ids[i[k::3]],fn)
    nm=nm[ids];nm/=np.linalg.norm(nm,axis=1,keepdims=True)+1e-12
    if ((v-v.mean(0))*nm).sum()<0:nm=-nm;i=i.reshape(-1,3)[:,::-1].ravel().copy()
    out.append({'attributes':{'POSITION':add(v.astype('f4'),'VEC3',5126),'NORMAL':add(nm.astype('f4'),'VEC3',5126)},'indices':add(i,'SCALAR',5125),'material':m})
def spl(p,k=6):
    p=np.array(p,float);q=np.concatenate([p[:1],p,p[-1:]])
    return np.array([.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for a,b,c,d in (q[i-1:i+3] for i in range(1,len(q)-2)) for t in np.linspace(0,1,k,endpoint=False)]+[p[-1]])
def se(v,e):return np.sign(v)*abs(v)**e
def loft(sec,m,e=.85):
    s=spl(sec);th=np.linspace(0,2*np.pi,40,endpoint=False)
    rows=[[(w*se(np.cos(a),e),y+h*se(np.sin(a),e),z) for a in th] for z,y,w,h in s]
    mesh([[(0,s[0][1],s[0][0])]*40]+rows+[[(0,s[-1][1],s[-1][0])]*40],m)
def tube(pts,r,m):
    p=np.array(pts,float);rows=[]
    for j,q in enumerate(p):
        t=p[min(j+1,len(p)-1)]-p[max(j-1,0)];t/=np.linalg.norm(t)
        a=np.cross(t,(0,1,0) if abs(t[1])<.9 else (1,0,0));a/=np.linalg.norm(a);b=np.cross(t,a)
        rows.append([q+r*(np.cos(s)*a+np.sin(s)*b) for s in np.linspace(0,2*np.pi,8,endpoint=False)])
    mesh(rows,m)
# tangki teardrop: ekornya turun menyatu dengan jok
T=[(-.06,.838,.11,.04),(.04,.862,.128,.075),(.15,.892,.158,.115),(.27,.91,.17,.118),(.38,.915,.14,.105),(.46,.915,.085,.065),(.50,.915,.03,.025)]
loft(T,BLK)
S=spl(T)
def side(s,h_,z0,z1,off=.002):
    return [(s*(w*(1-abs(h_)**(2/.85))**(.85/2)+off),y+h*h_,z) for z,y,w,h in S if z0<=z<=z1]
for s in (-1,1):
    tube(side(s,.12,-.03,.46),.0035,GLD)
    mesh([side(s,q,.0,.19,.004) for q in np.linspace(-.6,-.05,6)],LTH)  # bantalan lutut senada jok
loft([(.19,1.022,.036,.008),(.25,1.028,.036,.008)],MATTE)
tube([(0,1.025,.22),(0,1.046,.22)],.032,CHR)
# dudukan jok + buntut
loft([(-.66,.797,.1,.022),(-.35,.792,.112,.028),(-.02,.805,.108,.035)],MATTE,.6)
loft([(-.61,.815,.115,.033),(-.72,.818,.1,.04),(-.82,.81,.07,.033),(-.875,.805,.042,.022)],BLK,.75)
# side cover nomor, menutup segitiga rangka
O=[(-.43,.778),(-.25,.782),(-.07,.778),(-.085,.69),(-.17,.575),(-.29,.59)]
c=np.array(O+O[:3],float)
ring=np.concatenate([spl(c[[i-1,i,i+1,i+2]],6)[6:12] for i in range(1,len(O)+1)])
mid=ring.mean(0)
for s in (-1,1):
    lv=[(.108,.0),(.108,1),(.128,.99),(.136,.9),(.138,.0)]
    mesh([[(s*x,*(mid+(q-mid)*k)[::-1]) for q in ring] for x,k in lv],BLK)
    tube([(s*.14,*(mid+(q-mid)*.78)[::-1]) for q in np.concatenate([ring,ring[:1]])],.0028,GLD)
# ---- detail silinder
ALU=mat('b9bdc4',1,.3);DRK=mat('26282c',1,.5);TAN=mat('8a6a45',0,.9);TAN2=mat('6e5236',0,.9);RUB=mat('0c0c0d',0,1)
V=lambda *a:np.array(a,float)
U=lambda v:v/np.linalg.norm(v)
def basis(a):
    a=U(V(*a));e=U(np.cross(a,(0,1,0) if abs(a[1])<.9 else (1,0,0)));return a,e,np.cross(a,e)
def cyl(c,ax,r,h,m,k=32):
    a,e,f=basis(ax);b=min(r,h)*.18
    mesh([[V(*c)+a*y+q*(np.cos(t)*e+np.sin(t)*f) for t in np.linspace(0,2*np.pi,k,endpoint=False)] for y,q in ((-h/2,0),(-h/2,r-b),(-h/2+b,r),(h/2-b,r),(h/2,r-b),(h/2,0))],m)
def torus(c,ax,R,r,m):
    a,e,f=basis(ax)
    mesh([[V(*c)+(R+r*np.cos(s))*(np.cos(t)*e+np.sin(t)*f)+a*r*np.sin(s) for s in np.linspace(0,2*np.pi,10,endpoint=False)] for t in np.linspace(0,2*np.pi,41)],m)
def bolts(c,R,n,r,m,x=(1,0,0),h=.012):
    a,e,f=basis(x)
    for i in range(n):
        t=i*2*np.pi/n+.4;cyl(V(*c)+R*(np.cos(t)*e+np.sin(t)*f),x,r,h,m,6)
# bibir sirip silinder dipoles
a=U(V(0,1,.26));e2=V(0,-a[2],a[1])
for i in range(9):
    o=V(0,.495+i*.0182,.094+i*.0047)
    tube([o+(.096+.004*(i>3))*se(np.cos(t),.5)*V(1,0,0)+.083*se(np.sin(t),.5)*e2 for t in np.linspace(0,2*np.pi,49)],.0032,ALU)
# head: baut tanam + tutup klep
for x in (-.042,.042):
    for dz in (-.045,.045):
        o=V(x,.752,.147+dz);cyl(o,a,.012,.008,CHR);cyl(o+a*.01,a,.007,.014,CHR,6)
for s in (-1,1):
    o=V(s*.07,.71,.145);cyl(o,(1,0,0),.03,.018,ALU);torus(o+V(s*.01,0,0),(1,0,0),.019,.003,CHR);bolts(o+V(s*.011,0,0),.011,3,.0035,DRK,h=.006)
# tutup bak mesin bertingkat
for s in (-1,1):
    o=V(s*.152,.39,.02)
    cyl(o,(1,0,0),.074,.014,DRK);torus(o+V(s*.007,0,0),(1,0,0),.074,.005,CHR)
    cyl(o+V(s*.011,0,0),(1,0,0),.05,.012,ALU);torus(o+V(s*.018,0,0),(1,0,0),.034,.0025,DRK)
    cyl(o+V(s*.02,0,0),(1,0,0),.018,.012,CHR,6);bolts(o+V(s*.009,0,0),.062,8,.0055,CHR)
# karburator + pod filter
p0,p1=V(0,.665,-.12),V(-.085,.66,-.25);d_=U(p1-p0)
cyl(p0+d_*.03,d_,.03,.07,ALU);cyl(p0+d_*.11,d_,.05,.09,RUB)
for i in range(6):torus(p0+d_*(.078+i*.013),d_,.051,.0032,DRK)
cyl(p0+d_*.162,d_,.052,.014,CHR)
# heat wrap knalpot + flensa
path=spl([(.07,.6,.235),(.098,.555,.29),(.138,.40,.31),(.152,.30,.24)],14)
for i,q in enumerate(path[2:-1]):torus(q,path[i+3]-path[i+1],.029,.0062,TAN if i%2 else TAN2)
for q in (path[2],path[-1]):torus(q,path[-1]-path[-3] if q[1]<.4 else path[3]-path[1],.035,.005,CHR)
# muffler: klem, tameng panas berlubang, ujung
m0,m1=V(.19,.41,-.66),V(.19,.457,-.94);ax=m1-m0
for k in (.12,.88):torus(m0+ax*k,ax,.057,.006,CHR)
tube([m0+ax*k+V(.058,.012,0) for k in (.2,.8)],.016,DRK)
for i in range(6):cyl(m0+ax*(.27+i*.092)+V(.074,.012,0),(1,0,0),.0075,.005,CHR,16)
cyl(m1+U(ax)*.02,ax,.053,.022,CHR);cyl(m1+U(ax)*.033,ax,.03,.012,RUB);torus(m1+U(ax)*.038,ax,.031,.004,ALU)
# shockbreaker: tabung reservoir emas
t0,t1=V(.128,.75,-.51),V(.128,.42,-.68);ax=U(t1-t0)
for s in (-1,1):
    m=V(s,1,1)
    o=(t0+ax*.09+V(.036,0,-.022))*m
    cyl(o,ax*m,.02,.11,GLD);cyl(o-ax*.062*m,ax*m,.022,.014,CHR);tube([(t0+ax*.04)*m,o-ax*.05*m],.007,CHR)
    for k in (.06,.31):torus((t0+ax*k)*m,ax*m,.027,.007,GLD)
# roda: tromol, baut, mur as
body=out
def hub(name):
    global out
    node=next(x for x in J['nodes'] if x.get('name')==name);out=J['meshes'][node['mesh']]['primitives']
for w in ('fw','bw'):
    hub(w)
    for s in (-1,1):
        cyl((s*.062,0,0),(1,0,0),.058,.022,DRK);torus((s*.074,0,0),(1,0,0),.056,.004,ALU)
        bolts((s*.075,0,0),.04,6,.006,CHR);cyl((s*.086,0,0),(1,0,0),.02,.022,CHR,6)
# garpu + lampu (koordinat relatif setang)
hub('setang');F=V(0,0,-.55)
for s in (-1,1):
    top,axle=V(s*.11,1.045,.515),V(s*.11,.375,.75);ax=top-axle
    for k,m_ in ((.09,GLD),(.4,CHR),(.93,GLD)):torus(axle+ax*k+F,ax,.031,.0065,m_)
    cyl(top+U(ax)*.028+F,ax,.022,.014,GLD,6)
    cyl(V(s*.115,.9,.655)+F,(1,0,0),.017,.016,CHR,6)
torus(V(0,.9,.65)+F,(0,0,1),.109,.005,CHR)
out=body
prims[:]=out
J['asset']['extras']={'rapi':1};J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
