# Tekstur prosedural 256px (albedo + normal) + UV box-projection untuk motor (bukan rider/tangan)
import json,struct,sys,io,numpy as np
from PIL import Image
P=sys.argv[1];d=open(P,'rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);B=bytearray(d[28+n:])
if J['asset'].get('extras',{}).get('tekstur'): sys.exit('sudah')
rng=np.random.default_rng(7);N=256
def noise(lo,hi,sx=1,sy=1):
    fy,fx=np.meshgrid(np.fft.fftfreq(N)*N,np.fft.fftfreq(N)*N,indexing='ij');r=np.hypot(fx*sx,fy*sy)
    a=np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N,N)))*((r>=lo)&(r<=hi))));return np.clip(a/(a.std()*2.5),-1,1)
yy,xx=np.mgrid[0:N,0:N]/N
weave=np.sin(2*np.pi*16*(xx+yy))*.5+np.sin(2*np.pi*48*(xx-yy))*.3
hexa=np.cos(2*np.pi*16*xx)+np.cos(2*np.pi*(8*xx+14*yy))+np.cos(2*np.pi*(8*xx-14*yy))
# nama: (albedo 0..1, height, kekuatan normal, tiles per meter)
KIND={'kulit':(.86+.14*noise(14,40),noise(16,34),2.2,9),
 'cat':(np.clip(.93+.07*noise(60,128)+.06*(noise(1,5)),0,1),noise(40,90),.25,6),
 'cor':(.82+.18*noise(20,90),noise(30,70),1.1,10),
 'karet':(.8+.2*noise(8,60),noise(24,64),1.3,10),
 'logam':(.86+.14*noise(2,90,9,.6),noise(3,90,9,.6),.6,7),
 'lilitan':(.76+.18*weave+.08*noise(20,90),weave,2.0,14),
 'lensa':(.72+.09*hexa,hexa/3,3.0,8)}
J.setdefault('images',[]);J.setdefault('textures',[]);J.setdefault('samplers',[]).append({'wrapS':10497,'wrapT':10497,'magFilter':9729,'minFilter':9987});smp=len(J['samplers'])-1
def view(raw):
    while len(B)%4:B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':len(raw)});B.extend(raw);return len(J['bufferViews'])-1
def tex(name,arr):
    f=io.BytesIO();Image.fromarray(np.clip(arr*255,0,255).astype(np.uint8)).save(f,'PNG',optimize=True)
    J['images'].append({'name':name,'mimeType':'image/png','bufferView':view(f.getvalue())});J['textures'].append({'source':len(J['images'])-1,'sampler':smp});return len(J['textures'])-1
TX={}
for k,(al,h,s,t) in KIND.items():
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*s/2;gy=(np.roll(h,-1,0)-np.roll(h,1,0))*s/2
    nm=np.stack([-gx,gy,np.ones_like(h)],2);nm/=np.linalg.norm(nm,axis=2,keepdims=True)
    TX[k]=(tex('motor_%s'%k,np.repeat(al[:,:,None],3,2)),tex('motor_%s_n'%k,nm*.5+.5),t)
def kind(m):
    p=m.get('pbrMetallicRoughness',{});c=p.get('baseColorFactor',[1,1,1,1]);r,g,b=[x**(1/2.2) for x in c[:3]];me=p.get('metallicFactor',1);h='%02x%02x%02x'%(round(r*255),round(g*255),round(b*255))
    if 'emissiveFactor' in m and h!='c4140f': return None
    if h=='c4140f': return 'lensa'
    if h in('141414','3a3a3c','5a3923','5a3320','7a4a28'): return 'kulit'
    if h in('8a6a45','6e5236'): return 'lilitan'
    if h in('0c0c0d','141312','1c1c1e'): return 'karet'
    if h in('101012','222327','2a2c30','0a0a0b','2b2d30','26282c'): return 'cor'
    if me>=.7 and max(r,g,b)>.3: return 'logam'
    if max(r,g,b)<.3 or h=='d49a1c': return 'cat'
def get(i):
    a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(bytes(B),{5126:'f4',5125:'u4',5123:'u2'}[a['componentType']],a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
def acc(a,typ,ct):
    x={'bufferView':view(a.tobytes()),'componentType':ct,'count':len(a),'type':typ}
    if typ!='SCALAR':x.update(min=a.min(0).tolist(),max=a.max(0).tolist())
    J['accessors'].append(x);return len(J['accessors'])-1
skip=set();bike=[]
def walk(i,off):
    x=J['nodes'][i];off=off or x.get('name') in('rider','tangan')
    if 'mesh' in x and not off: bike.append(x['mesh'])
    for c in x.get('children',[]): walk(c,off)
for r in J['scenes'][0]['nodes']: walk(r,False)
clone={};cnt={}
for mi in set(bike):
    for p in J['meshes'][mi]['primitives']:
        k=kind(J['materials'][p['material']])
        if not k: continue
        v=get(p['attributes']['POSITION']);ix=get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))
        nr=get(p['attributes']['NORMAL'])[ix];v=v[ix];t=v.reshape(-1,3,3)
        ax=np.abs(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])).argmax(1).repeat(3)
        uv=np.where((ax==0)[:,None],v[:,[2,1]],np.where((ax==1)[:,None],v[:,[0,2]],v[:,[0,1]]))*[1,-1]*TX[k][2]
        row=np.concatenate([v,nr,uv],1).astype('f4');u,inv=np.unique(row,axis=0,return_inverse=True)
        p['attributes']={'POSITION':acc(np.ascontiguousarray(u[:,:3]),'VEC3',5126),'NORMAL':acc(np.ascontiguousarray(u[:,3:6]),'VEC3',5126),'TEXCOORD_0':acc(np.ascontiguousarray(u[:,6:]),'VEC2',5126)}
        p['indices']=acc(inv.ravel().astype('u4'),'SCALAR',5125)
        key=(p['material'],k)
        if key not in clone:
            m=json.loads(json.dumps(J['materials'][p['material']]));m['name']='tex_%s_%d'%(k,len(clone))
            m['pbrMetallicRoughness']['baseColorTexture']={'index':TX[k][0]};m['normalTexture']={'index':TX[k][1]}
            J['materials'].append(m);clone[key]=len(J['materials'])-1
        p['material']=clone[key];cnt[k]=cnt.get(k,0)+1
# buang data lama yang tak terpakai
use={}
def A(i): use.setdefault(i,len(use));return use[i]
for m in J['meshes']:
    for p in m['primitives']:
        p['attributes']={k:A(v) for k,v in p['attributes'].items()}
        if 'indices' in p:p['indices']=A(p['indices'])
acs=[J['accessors'][i] for i in use];C=bytearray();bv=[];bm={}
def mv(i):
    if i not in bm:
        v=dict(J['bufferViews'][i]);o=v.get('byteOffset',0)
        while len(C)%4:C.append(0)
        v['byteOffset']=len(C);C.extend(B[o:o+v['byteLength']]);bm[i]=len(bv);bv.append(v)
    return bm[i]
for a in acs:a['bufferView']=mv(a['bufferView'])
for i in J['images']:
    if 'bufferView' in i:i['bufferView']=mv(i['bufferView'])
J.update(accessors=acs,bufferViews=bv,buffers=[{'byteLength':len(C)+(-len(C))%4}]);J['asset'].setdefault('extras',{})['tekstur']=1
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);C+=bytes(-len(C)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(C))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(C),b'BIN\0')+C)
print(cnt,len(C)//1024,'KB')
