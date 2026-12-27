# Bangun ulang kokpit: stang clubman hitam, raiser, saklar, tuas, spion jalu, posisi tangan.
# Urutan: pisah_spion.py, pisah_tangan.py, lalu skrip ini (sekali saja).
import json,struct,sys,numpy as np
sys.path.insert(0,'tools'); from comp import comps
d=open('motor.glb','rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);B=bytearray(d[28+n:])
if J['asset'].get('extras',{}).get('clubman'): sys.exit('sudah clubman')
N=J['nodes'];V=lambda *a:np.array(a,float);U=lambda v:v/np.linalg.norm(v)
def idx(nm): return next(i for i,x in enumerate(N) if x.get('name')==nm)
def get(i):
    a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    t={5126:'f4',5125:'u4',5123:'u2'}[a['componentType']]
    return np.frombuffer(bytes(B[v.get('byteOffset',0)+a.get('byteOffset',0):][:a['count']*k*np.dtype(t).itemsize]),t).reshape(-1,k)
def add(a,typ,ct):
    while len(B)%4:B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes});B.extend(a.tobytes())
    x={'bufferView':len(J['bufferViews'])-1,'componentType':ct,'count':len(a),'type':typ}
    if typ=='VEC3':x.update(min=a.min(0).tolist(),max=a.max(0).tolist())
    J['accessors'].append(x);return len(J['accessors'])-1
def mat(c,me,ro):
    J['materials'].append({'name':'cm_'+c,'doubleSided':True,'pbrMetallicRoughness':{'baseColorFactor':[(int(c[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1],'metallicFactor':me,'roughnessFactor':ro}});return len(J['materials'])-1
HITAM=mat('1b1c1f',.4,.35);DOF=mat('121214',0,.8);KARET=mat('0b0b0c',0,1);PERAK=mat('c4c9cf',1,.25);MERAH=mat('c62a22',0,.5);KUNING=mat('d99a1e',0,.5);KACA=mat('202a33',1,.05)

# ---- geometri (koordinat dunia; setang berada di z=+0.55)
out=[];ASAL=V(0,0,.55)
def mesh(rows,m):
    g=np.array(rows,float);g=np.concatenate([g,g[:,:1]],1);r,c,_=g.shape;v=g.reshape(-1,3)-ASAL
    i=np.array([k for y in range(r-1) for x in range(c-1) for a in [y*c+x] for k in(a,a+1,a+c,a+1,a+c+1,a+c)],'u4')
    ids=np.arange(r*c).reshape(r,c);ids[:,-1]=ids[:,0];ids=ids.ravel();t=v[i].reshape(-1,3,3)
    fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);nm=np.zeros((r*c,3))
    for k in range(3):np.add.at(nm,ids[i[k::3]],fn)
    nm=nm[ids];nm/=np.linalg.norm(nm,axis=1,keepdims=True)+1e-12
    if ((v-v.mean(0))*nm).sum()<0:nm=-nm;i=i.reshape(-1,3)[:,::-1].ravel().copy()
    out.append({'attributes':{'POSITION':add(v.astype('f4'),'VEC3',5126),'NORMAL':add(nm.astype('f4'),'VEC3',5126)},'indices':add(i,'SCALAR',5125),'material':m})
def bingkai(t):
    t=U(t);a=U(np.cross(t,(0,1,0) if abs(t[1])<.9 else (1,0,0)));return t,a,np.cross(t,a)
def tube(p,r,m,k=16):  # pipa dengan ujung tertutup
    p=[V(*q) for q in p];rows=[]
    for j,q in enumerate(p):
        _,a,b=bingkai(p[min(j+1,len(p)-1)]-p[max(j-1,0)])
        rows.append([q+r*(np.cos(s)*a+np.sin(s)*b) for s in np.linspace(0,2*np.pi,k,endpoint=False)])
    mesh([[p[0]]*k]+rows+[[p[-1]]*k],m)
def cyl(c,ax,r,h,m,k=28):
    a,e,f=bingkai(V(*ax));b=min(r,h)*.22
    mesh([[V(*c)+a*y+q*(np.cos(t)*e+np.sin(t)*f) for t in np.linspace(0,2*np.pi,k,endpoint=False)] for y,q in ((-h/2,0),(-h/2,r-b),(-h/2+b,r),(h/2-b,r),(h/2,r-b),(h/2,0))],m)
def kotak(c,sx,sy,sz,m,arah=(1,0,0),e=.45):  # balok membulat, sumbu panjang = arah
    x=U(V(*arah));z=U(np.cross(x,(0,1,0)));y=np.cross(z,x);se=lambda v:np.sign(v)*abs(v)**e
    mesh([[V(*c)+x*sx/2*se(np.sin(la))+y*sy/2*se(np.cos(la))*se(np.cos(lo))+z*sz/2*se(np.cos(la))*se(np.sin(lo)) for lo in np.linspace(-np.pi,np.pi,24,endpoint=False)] for la in np.linspace(-np.pi/2,np.pi/2,13)],m)
def halus(p,k=8):
    p=np.array(p,float);q=np.concatenate([p[:1],p,p[-1:]])
    return [.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d_)*t*t+(3*b-a-3*c+d_)*t**3) for a,b,c,d_ in (q[i-1:i+3] for i in range(1,len(q)-2)) for t in np.linspace(0,1,k,endpoint=False)]+[p[-1]]

# segitiga atas + tutup garpu
kotak((0,1.026,.512),.29,.03,.085,HITAM,e=.3)
for s in (-1,1):
    cyl((s*.11,1.046,.515),(0,1,.3),.034,.02,DOF);cyl((s*.11,1.06,.519),(0,1,.3),.022,.014,PERAK,6)
cyl((0,1.047,.522),(0,1,.3),.02,.016,PERAK,6)
# raiser + tutup berbaut
for s in (-1,1):
    cyl((s*.055,1.052,.49),(0,1,0),.022,.035,HITAM)
    kotak((s*.055,1.078,.49),.046,.042,.052,HITAM,e=.3)
    for dz in (-.016,.016):
        cyl((s*.055,1.1,.49+dz),(0,1,0),.0085,.007,PERAK);cyl((s*.055,1.104,.49+dz),(0,1,0),.0045,.005,DOF,6)
# pipa stang clubman (satu batang utuh)
kanan=[(0,1.075,.49),(.11,1.075,.49),(.165,1.077,.497),(.205,1.079,.517),(.24,1.075,.522),(.28,1.064,.502),(.335,1.045,.462),(.42,1.022,.422),(.465,1.01,.4)]
tube(halus([(-x,y,z) for x,y,z in kanan[::-1]]+kanan[1:]),.0165,HITAM)
AS={}
for s in (-1,1):
    g0,g1=V(s*.335,1.045,.462),V(s*.462,1.011,.402);u=U(g1-g0);AS[s]=(g0,g1)
    tube([g0,g1],.0215,KARET,20)
    for k in np.linspace(.08,.94,9): tube([g0+(g1-g0)*k-u*.002,g0+(g1-g0)*k+u*.002],.0232,DOF,20)
    cyl(g0,u,.029,.009,KARET);cyl(g1+u*.008,u,.0215,.016,PERAK)
    # rumah saklar menempel rapat di pangkal grip
    c=g0-u*.03
    kotak(c,.052,.058,.062,DOF,u)
    kotak(c+V(0,.031,0),.036,.01,.034,HITAM,u)
    if s>0:
        for dz,m in ((.012,KUNING),(-.014,PERAK)): cyl(c+V(0,.04,dz),(0,1,0),.0075,.012,m)
    else:
        kotak(c+V(0,.042,-.006),.018,.016,.026,MERAH,u)
    # dudukan tuas, tuas, baut
    p=g0-u*.066
    kotak(p,.026,.04,.05,HITAM,u)
    cyl(p+V(0,.012,.036),(0,1,0),.012,.026,PERAK)
    tube(halus([p+V(0,0,.03),p+V(s*.035,.002,.058),p+V(s*.09,-.012,.052),p+V(s*.145,-.03,.022),p+V(s*.175,-.038,.002)],6),.0075,HITAM,10)
    cyl(p+V(s*.175,-.038,.002),(s,-.2,-.6),.0095,.012,HITAM)
    # kabel pendek rapi menuju lampu
    tube(halus([p+V(0,.012,.03),(s*.2,1.11,.57),(s*.11,1.085,.62),(s*.06,.99,.655)]),.0065,KARET,8)
    tube(halus([c+V(0,-.02,.028),(s*.21,1.03,.57),(s*.12,.99,.6),(s*.07,.95,.63)]),.0055,DOF,8)
# tabung minyak rem (kanan) dan spion kiri tidak perlu tabung
g0,g1=AS[-1];p=g0-U(g1-g0)*.066
cyl(p+V(0,.047,.012),(0,1,0),.027,.038,DOF);cyl(p+V(0,.071,.012),(0,1,0),.029,.009,PERAK)
# dudukan speedometer
for s in (-1,1): tube([(s*.045,1.07,.52),(s*.04,1.072,.572),(s*.035,1.1,.604)],.009,HITAM,8)
badan=out

# ---- buang kokpit lama, pasang yang baru
S=N[idx('setang')];M=J['meshes'][S['mesh']];sisa=[]
for p in M['primitives']:
    v=get(p['attributes']['POSITION']);ix=(get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))).reshape(-1,3);t=v[ix]
    keep=np.ones(len(ix),bool)
    for k in comps(t):
        q=t[k].reshape(-1,3);a,b=q.min(0),q.max(0)
        if a[1]>.935 or (b[1]>1.0 and max(-a[0],b[0])>.2): keep[k]=False
    if keep.all(): sisa.append(p); continue
    if not keep.any(): continue
    u,inv=np.unique(ix[keep],return_inverse=True)
    q=dict(p,attributes={k:add(get(i)[u].copy(),J['accessors'][i]['type'],J['accessors'][i]['componentType']) for k,i in p['attributes'].items()})
    q['indices']=add(inv.ravel().astype('u4'),'SCALAR',5125);sisa.append(q)
M['primitives']=sisa+badan
# spion jalu: titik asal node = ujung stang, bentuk dasar menggantung (bawah)
for s,nm in ((1,'spion_l'),(-1,'spion_r')):
    E=AS[s][1]+U(AS[s][1]-AS[s][0])*.014;out=[];ASAL=E
    C=E+V(s*.038,-.1,.012)
    tube(halus([E,E+V(s*.02,-.004,0),E+V(s*.03,-.03,.012),C+V(0,.04,.014)]),.0075,HITAM,10)
    cyl(E+V(s*.004,0,0),(s,0,0),.015,.022,HITAM)
    cyl(C+V(0,0,.008),(0,0,1),.053,.022,HITAM,40);cyl(C+V(0,0,-.004),(0,0,1),.047,.004,PERAK,40);cyl(C+V(0,0,-.0065),(0,0,1),.043,.002,KACA,40)
    x=N[idx(nm)];x['translation']=(E-V(0,0,.55)).tolist();J['meshes'][x['mesh']]['primitives']=out
# tangan dipindah ke grip baru; lengan bawah tetap mengarah ke badan
T=V(*N[idx('tangan')]['translation'])+V(*N[idx('front')]['translation'])
for s,nm in ((1,'tangan_l'),(-1,'tangan_r')):
    g0,g1=AS[s];lama=V(s*.415,1.02,.472);baru=g0+(g1-g0)*.56
    a,b=V(s,0,0),U(g1-g0);x=np.cross(a,b);c=a@b;K=np.array([[0,-x[2],x[1]],[x[2],0,-x[0]],[-x[1],x[0],0]]);R=np.eye(3)+K+K@K/(1+c)
    for ci in N[idx(nm)]['children']:
        off=T+V(*N[ci].get('translation',[0,0,0]))
        for p in J['meshes'][N[ci]['mesh']]['primitives']:
            at=p['attributes'];v=get(at['POSITION'])+off
            w=np.clip((v[:,2]-.34)/.09,0,1)[:,None];w=w*w*(3-2*w)
            v2=(v+(baru-lama))*(1-w)+((v-lama)@R.T+baru)*w
            at['POSITION']=add((v2-off).astype('f4'),'VEC3',5126)
            if 'NORMAL' in at:
                nn=get(at['NORMAL']);nn2=nn*(1-w)+(nn@R.T)*w;at['NORMAL']=add((nn2/np.linalg.norm(nn2,axis=1,keepdims=True)).astype('f4'),'VEC3',5126)
J['asset'].setdefault('extras',{})['clubman']=1;J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open('motor.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
for x in (-1,1): print(x,'bar end',(AS[x][1]+U(AS[x][1]-AS[x][0])*.014).round(4),'grip',(AS[x][0]+(AS[x][1]-AS[x][0])*.56).round(4))
