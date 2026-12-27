# Pisahkan spion jalu dari mesh setang menjadi node spion_l / spion_r (bisa dibalik di game).
# Jalankan sekali dari akar proyek; diulang lagi setelah motor.glb dibuat ulang.
import json,struct,sys,numpy as np
sys.path.insert(0,'tools'); from comp import comps
d=open('motor.glb','rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);B=bytearray(d[28+n:])
if any(x.get('name')=='spion_l' for x in J['nodes']): sys.exit('sudah dipisah')
def get(i):
    a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    t={5126:'f4',5125:'u4',5123:'u2'}[a['componentType']]
    assert v.get('byteStride',0) in (0,k*np.dtype(t).itemsize)
    return np.frombuffer(bytes(B),t,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
def add(a,typ,ct):
    while len(B)%4:B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes});B.extend(a.tobytes())
    x={'bufferView':len(J['bufferViews'])-1,'componentType':ct,'count':len(a),'type':typ}
    if typ=='VEC3':x.update(min=a.min(0).tolist(),max=a.max(0).tolist())
    J['accessors'].append(x);return len(J['accessors'])-1
si=next(i for i,x in enumerate(J['nodes']) if x.get('name')=='setang')
out={'l':[],'r':[]};sisa=[]
for p in J['meshes'][J['nodes'][si]['mesh']]['primitives']:
    v=get(p['attributes']['POSITION']);ix=(get(p['indices']).ravel() if 'indices' in p else np.arange(len(v))).reshape(-1,3);t=v[ix]
    side=np.full(len(ix),'s')
    for k in comps(t):
        q=t[k].reshape(-1,3);a,b=q.min(0),q.max(0);m=(a+b)/2
        if abs(m[0])>.43 and max(-a[0],b[0])>.47 and m[1]>1.0 and a[2]>-.12 and b[2]<.02: side[k]='l' if m[0]>0 else 'r'
    for s in 'slr':
        keep=side==s
        if not keep.any(): continue
        u,inv=np.unique(ix[keep],return_inverse=True)
        at={k:add(get(i)[u].copy(),J['accessors'][i]['type'],J['accessors'][i]['componentType']) for k,i in p['attributes'].items()}
        q={'attributes':at,'indices':add(inv.ravel().astype('u4'),'SCALAR',5125)}
        if 'material' in p: q['material']=p['material']
        (sisa if s=='s' else out[s]).append(q)
assert out['l'] and out['r'],'spion tidak ketemu'
J['meshes'][J['nodes'][si]['mesh']]['primitives']=sisa
for s in 'lr':
    J['meshes'].append({'primitives':out[s]});J['nodes'].append({'name':'spion_'+s,'mesh':len(J['meshes'])-1})
    J['nodes'][si].setdefault('children',[]).append(len(J['nodes'])-1)
    print(s,len(out[s]),'bagian')
J['buffers']=[{'byteLength':len(B)+(-len(B))%4}]
s=json.dumps(J).encode();s+=b' '*(-len(s)%4);B+=bytes(-len(B)%4)
open('motor.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
