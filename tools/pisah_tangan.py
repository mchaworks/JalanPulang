# Kelompokkan bagian "tangan" menjadi tangan_l / tangan_r. Jalankan sekali dari akar proyek.
import json,struct,sys
d=open('motor.glb','rb').read();n=struct.unpack('<I',d[12:16])[0];J=json.loads(d[20:20+n]);bin_=d[20+n:]
N=J['nodes']
if any(x.get('name')=='tangan_l' for x in N): sys.exit('sudah dipisah')
h=next(x for x in N if x.get('name')=='tangan')
def tengah(i):
    x=N[i];a=[J['accessors'][p['attributes']['POSITION']] for p in J['meshes'][x['mesh']]['primitives']]
    return x.get('translation',[0])[0]+(min(q['min'][0] for q in a)+max(q['max'][0] for q in a))/2
kiri=[i for i in h['children'] if tengah(i)>0];kanan=[i for i in h['children'] if i not in kiri]
h['children']=[]
for nama,isi in (('tangan_l',kiri),('tangan_r',kanan)):
    N.append({'name':nama,'children':isi});h['children'].append(len(N)-1);print(nama,len(isi))
s=json.dumps(J).encode();s+=b' '*(-len(s)%4)
open('motor.glb','wb').write(struct.pack('<4sII',b'glTF',2,20+len(s)+len(bin_))+struct.pack('<I4s',len(s),b'JSON')+s+bin_)
