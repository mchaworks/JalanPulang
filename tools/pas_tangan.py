# Geser tangan ke depan supaya jari melingkari grip (bukan menembus). Sekali saja, setelah stang_clubman.py.
import json,struct,sys,numpy as np
d=open('motor.glb','rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);B=bytearray(d[28+n:]);N=J['nodes']
if J['asset'].get('extras',{}).get('pas_tangan'): sys.exit('sudah pas')
def idx(s):return next(i for i,x in enumerate(N) if x.get('name')==s)
T=np.array(N[idx('tangan')]['translation'])+N[idx('front')]['translation']
for s,nm in ((1,'tangan_l'),(-1,'tangan_r')):
    g0=np.array((s*.335,1.045,.462));u=np.array((s*.462,1.011,.402))-g0;u/=np.linalg.norm(u)
    maju=np.cross(u,(0,1,0))*s;maju/=np.linalg.norm(maju)
    for c in N[idx(nm)]['children']:
        for p in J['meshes'][N[c]['mesh']]['primitives']:
            a=J['accessors'][p['attributes']['POSITION']];o=J['bufferViews'][a['bufferView']].get('byteOffset',0)+a.get('byteOffset',0)
            assert not J['bufferViews'][a['bufferView']].get('byteStride',0) in range(13,256)
            v=np.frombuffer(bytes(B[o:o+a['count']*12]),'f4').reshape(-1,3).astype(float)
            w=v+T+N[c].get('translation',[0,0,0])
            k=np.clip((w[:,2]-.34)/.07,0,1)[:,None]
            geser=maju*.021
            q=w-g0;jarak=lambda x:np.linalg.norm(x-np.outer(x@u,u),axis=1)
            if a['count']==357 and jarak(q).max()<.07:  # jempol: turunkan sampai tidak menembus
                for turun in np.arange(0,.03,.001):
                    if jarak(q+geser-(0,turun,0)).min()>=.019: break
                geser=geser-(0,turun,0);print(nm,'jempol turun',turun.round(3))
            v=(v+geser*k).astype('f4');B[o:o+v.nbytes]=v.tobytes();a.update(min=v.min(0).tolist(),max=v.max(0).tolist())
J['asset'].setdefault('extras',{})['pas_tangan']=1
s=json.dumps(J).encode();s+=b' '*(-len(s)%4)
open('motor.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(B))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(B),b'BIN\0')+B)
