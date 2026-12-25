# Motor japstyle (acuan XSR155): jari-jari, tangki teardrop, jok tuck-and-roll, LED bulat
import json,struct,sys,numpy as np
P=sys.argv[1] if len(sys.argv)>1 else 'motor.glb'
d=open(P,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; J=json.loads(d[20:20+n]); B=bytearray(d[28+n:])
N=J['nodes']; MAT={}; OUT={'root':[],'front':[],'fw':[],'bw':[],'tangan':[]}; TRI=[]
ORG={'root':(0,0,0),'front':(0,0,.55),'fw':(0,.375,.75),'bw':(0,.375,-.68),'tangan':(0,0,.55)}
def V(*a): return np.array(a,float)
def unit(v): return v/(np.linalg.norm(v)+1e-9)
def mat(c,metal,rough):
    if c+str(metal) not in MAT:
        lin=[(int(c[i:i+2],16)/255)**2.2 for i in (0,2,4)]
        J['materials'].append({'pbrMetallicRoughness':{'baseColorFactor':lin+[1],'metallicFactor':metal,'roughnessFactor':rough},'doubleSided':True})
        MAT[c+str(metal)]=len(J['materials'])-1
    return MAT[c+str(metal)]
BLK=('17181a',0,.6); RUB=('0c0c0d',0,1); CHR=('c9ccd1',1,.2); ALU=('8b8f96',1,.4); GLD=('b98d3e',1,.4)
PNT=('c9d3d8',.3,.25); CRM=('e8dfc8',0,.4); LTH=('6b3f26',0,.8); RED=('c0231c',0,.2); AMB=('e8901a',0,.2); LED=('f4f7ff',0,.2)
def acc(a,typ,ct):
    while len(B)%4: B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes}); B.extend(a.tobytes())
    x={'bufferView':len(J['bufferViews'])-1,'componentType':ct,'count':len(a),'type':typ}
    if typ=='VEC3': x.update(min=a.min(0).tolist(),max=a.max(0).tolist())
    J['accessors'].append(x); return len(J['accessors'])-1
def grid(g,m,G,wrap=True):
    # g: array (baris, kolom, 3) -> permukaan halus
    g=np.array(g,float)
    if wrap: g=np.concatenate([g,g[:,:1]],1)
    r,c,_=g.shape; v=g.reshape(-1,3)-V(*ORG[G])
    w=g.shape[1]; i=np.array([k for y in range(r-1) for x in range(c-1) for a in [y*c+x] for k in (a,a+1,a+c,a+1,a+c+1,a+c)],np.uint32)
    ids=np.arange(r*c).reshape(r,c)
    if wrap: ids[:,-1]=ids[:,0]
    ids=ids.ravel(); t=v[i].reshape(-1,3,3); fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
    nm=np.zeros((r*c,3))
    for k in range(3): np.add.at(nm,ids[i[k::3]],fn)
    nm=nm[ids]; nm/=np.linalg.norm(nm,axis=1,keepdims=True)+1e-12
    TRI.append((g.reshape(-1,3)[i].reshape(-1,3,3),m[0],G))
    J['meshes'].append({'primitives':[{'attributes':{'POSITION':acc(v.astype('f4'),'VEC3',5126),'NORMAL':acc(nm.astype('f4'),'VEC3',5126)},'indices':acc(i,'SCALAR',5125),'material':mat(*m)}]})
    N.append({'mesh':len(J['meshes'])-1}); OUT[G].append(len(N)-1)
def spline(p,n=9):
    p=np.array(p,float); q=np.concatenate([p[:1],p,p[-1:]]); out=[]
    for i in range(1,len(q)-2):
        a,b,c,d=q[i-1:i+3]
        for t in np.linspace(0,1,n,endpoint=False):
            out.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return out+[p[-1]]
def tube(pts,r,m,G='root',k=10,smooth=True):
    p=[V(*x) for x in pts]; rr=r if isinstance(r,list) else [r]*len(p); rings=[]
    if smooth and 2<len(p)<20:
        rr=[x[0] for x in spline([[v,0,0] for v in rr])]; p=spline(p)
    if k>=8: k=max(k,16)
    prev=None
    for j,q in enumerate(p):
        t=unit(p[min(j+1,len(p)-1)]-p[max(j-1,0)])
        a=unit(prev-t*(prev@t)) if prev is not None else unit(np.cross(t,V(0,1,0) if abs(t[1])<.9 else V(1,0,0))); prev=a; b=np.cross(t,a)
        rings.append([q+rr[j]*(np.cos(s)*a+np.sin(s)*b) for s in np.linspace(0,6.2832,k,endpoint=False)])
    grid([[p[0]]*k]+rings+[[p[-1]]*k],m,G)
def cyl(c,axis,r,h,m,G='root',k=32,bev=.006):
    k=max(k,18) if r>.012 else k; bev=min(bev,r*.45,h*.45)
    c=V(*c); a=unit(V(*axis))*h/2; u=unit(a)*bev
    q=[(np.sin(t),1-np.cos(t)) for t in np.linspace(0,1.5708,5)]
    tube([c-a+u*x for x,y in q]+[c+a-u*x for x,y in q[::-1]],[r-bev+bev*x for x,y in q]+[r-bev+bev*x for x,y in q[::-1]],m,G,k,False)
def ring(c,R,r,m,G,sx=1,k=72):
    c=V(*c)
    grid([[c+V(np.sin(t)*r*sx,(R+np.cos(t)*r)*np.sin(a),(R+np.cos(t)*r)*np.cos(a)) for t in np.linspace(0,6.2832,14,endpoint=False)] for a in np.linspace(0,6.2832,k+1)],m,G)
def loft(sec,m,G='root',k=48,e=.9,x=0):
    # sec: (z, y tengah, setengah lebar, setengah tinggi)
    sec=spline(sec,5)
    s=lambda v:np.sign(v)*abs(v)**e
    rows=[[V(x+w*s(np.cos(t)),y+h*s(np.sin(t)),z) for t in np.linspace(0,6.2832,k,endpoint=False)] for z,y,w,h in sec]
    grid([[V(x,sec[0][1],sec[0][0])]*k]+rows+[[V(x,sec[-1][1],sec[-1][0])]*k],m,G)
# ---- roda jari-jari + ban dual purpose + cakram
for G,z,w in (('fw',.75,.052),('bw',-.68,.068)):
    c=V(0,.375,z)
    ring(c,.375-w,w,RUB,G,.95)
    for x in (-.03,.03): ring(c+V(x,0,0),.262,.012,CHR,G)
    ring(c,.255,.016,BLK,G,1.8)
    cyl(c,(1,0,0),.045,.13,ALU,G)
    for i in range(36):
        a=i*.17453; s=-1 if i%2 else 1; b=a+(.55 if i%4<2 else -.55)
        tube([c+V(s*.06,.045*np.sin(a),.045*np.cos(a)),c+V(s*.008,.257*np.sin(b),.257*np.cos(b))],.0028,CHR,G,4)
    for x in (-.022,0,.022): ring(c+V(x,0,0),.3745-x*x*2,.0022,('1c1c1e',0,.9),G)
    ring(c+V(-.078,0,0),.135 if z>0 else .1,.019,ALU,G,.15)
    for i in range(6):
        a=i*1.0472; tube([c+V(-.07,0,0),c+V(-.078,.13*np.sin(a+.4),.13*np.cos(a+.4)) if z>0 else c+V(-.078,.095*np.sin(a),.095*np.cos(a))],.008,BLK,G,6)
ring((.072,.375,-.68),.115,.009,BLK,'bw',.5)
# ---- garpu USD emas, segitiga, spakbor, kaliper
for x in (-.11,.11):
    top=V(x,1.045,.515); axle=V(x,.375,.75); mid=axle+(top-axle)*.42
    tube([top,mid],.031,GLD,'front',16); tube([mid,axle],.02,CHR,'front',12)
    cyl(mid,top-axle,.035,.03,BLK,'front'); cyl(top,top-axle,.034,.035,ALU,'front'); cyl(axle,(1,0,0),.027,.05,BLK,'front')
tube([(-.078,.45,.66),(-.085,.48,.645)],.038,('a0231d',.5,.4),'front')
for y,z in ((1.0,.53),(.86,.58)): tube([(-.12,y,z),(0,y,z+.02),(.12,y,z)],.028,BLK,'front')
def fender(z,a0,a1,R,w,G):
    grid([[V(x*w,.375+(R-.03*x*x)*np.sin(a),z+(R-.03*x*x)*np.cos(a)) for x in np.linspace(-1,1,9)] for a in np.linspace(a0,a1,20)],('222a30',.5,.4),G,False)
fender(.75,.75,2.35,.41,.075,'front')
# ---- lampu LED bulat, stang, spion, sein
cyl((0,.9,.66),(0,0,1),.108,.11,BLK,'front',32,.02)
ring_pts=lambda R,z,y=.9:[(R*np.cos(a),y+R*np.sin(a),z) for a in np.linspace(0,6.2832,33)]
tube(ring_pts(.103,.718),.011,CHR,'front'); cyl((0,.9,.716),(0,0,1),.095,.008,('2a2f36',1,.2),'front',32)
tube(ring_pts(.066,.723),.006,LED,'front',6)
for y in (.928,.872): cyl((0,y,.724),(0,0,1),.024,.012,LED,'front')
for s in (-1,1):
    tube([(0,1.055,.515),(s*.1,1.062,.51),(s*.2,1.105,.47),(s*.33,1.112,.45),(s*.43,1.11,.44)],.016,CHR,'front')
    tube([(s*.37,1.111,.445),(s*.48,1.11,.44)],.022,RUB,'front'); cyl((s*.49,1.11,.44),(1,0,0),.024,.016,ALU,'front')
    tube([(s*.34,1.12,.475),(s*.38,1.11,.52),(s*.47,1.1,.5)],.006,ALU,'front',6)
    tube([(s*.33,1.12,.455),(s*.36,1.2,.47),(s*.4,1.26,.47)],.007,BLK,'front',6); cyl((s*.41,1.27,.47),(0,0,1),.055,.026,BLK,'front'); cyl((s*.41,1.27,.454),(0,0,1),.047,.004,CHR,'front')
    for z,y,G in ((.66,.9,'front'),(-.82,.76,'root')):
        tube([(s*.09,y,z),(s*.17,y,z)],.009,BLK,G,6); tube([(s*.17,y,z-.03),(s*.17,y,z+.02),(s*.17,y,z+.04)],[.018,.032,.02],AMB,G)
# ---- tangki teardrop + strip + tutup
tank=[(-.1,.855,.07,.035),(-.03,.875,.1,.07),(.08,.9,.14,.095),(.2,.93,.175,.11),(.31,.935,.165,.105),(.39,.925,.125,.09),(.45,.91,.07,.055)]
loft(tank,PNT)
cyl((0,1.043,.22),(0,1,0),.042,.018,CHR); cyl((0,1.055,.22),(0,1,0),.028,.008,ALU)
# ---- jok datar tuck-and-roll, behel, buritan
loft([(-.66,.85,.09,.03),(-.6,.855,.125,.04),(-.3,.845,.12,.042),(-.17,.845,.1,.045),(-.11,.86,.07,.025)],LTH,e=.75)
for i in range(9):
    z=-.62+i*.058; tube([(x,.884+.008*(1-(x/.11)**2),z) for x in np.linspace(-.105,.105,9)],.008,('5a3320',0,.8),k=8)
for s in (-1,1):
    tube([(s*.125,.822,-.04),(s*.135,.815,-.35),(s*.13,.822,-.64),(s*.06,.83,-.72),(0,.83,-.73)],.012,CHR)
    tube([(s*.09,.78,-.25),(s*.1,.79,-.55),(s*.05,.79,-.82)],.016,BLK)
loft([(-.82,.8,.03,.02),(-.72,.81,.085,.035),(-.55,.79,.1,.03)],PNT)
cyl((0,.795,-.84),(0,0,1),.045,.035,BLK); cyl((0,.795,-.862),(0,0,1),.035,.012,RED)
fender(-.68,1.15,2.3,.42,.085,'root')
tube([(0,.76,-.84),(0,.66,-.98)],.012,BLK); tube([(-.08,.66,-.985),(.08,.66,-.985)],.008,BLK); grid([[(x,y,-.99-(y-.6)*.2) for x in (-.085,.085)] for y in (.54,.66)],BLK,'root',False)
# ---- bagasi touring
BAG=('7a4a28',0,.75); STR=('2a1a10',0,.8)
for s in (-1,1):
    x=s*.255
    loft([(-.79,.64,.035,.085),(-.755,.645,.072,.115),(-.5,.645,.072,.115),(-.465,.64,.035,.085)],BAG,x=x,e=.55)
    loft([(-.77,.735,.078,.028),(-.49,.735,.078,.028)],('693c1f',0,.7),x=x,e=.55)
    for z in (-.71,-.55):
        tube([(x+s*.075,.76,z),(x+s*.083,.66,z),(x+s*.076,.57,z)],.008,STR); cyl((x+s*.087,.69,z),(1,0,0),.014,.008,CHR)
    tube([(s*.13,.82,-.55),(s*.18,.76,-.55),(s*.19,.6,-.57)],.01,BLK)
    tube([(s*.11,.92,-.5),(s*.12,.925,-.86),(0,.925,-.89)],.012,BLK)
    tube([(s*.115,.92,-.56),(s*.13,.82,-.6)],.01,BLK)
for z in (-.52,-.64,-.76): tube([(-.115,.92,z),(.115,.92,z)],.008,BLK)
tube([(-.17,1.0,-.73),(.17,1.0,-.73)],[.072,.072],('5d6248',0,.95),k=32)
for x in (-.1,.1): tube([(x,1.0+.074*np.sin(a),-.73+.074*np.cos(a)) for a in np.linspace(0,6.2832,25)],.007,STR,smooth=False)
# ---- rangka deltabox, lengan ayun, monoshock
for s in (-1,1):
    tube([(s*.03,.86,.5),(s*.07,.81,.38),(s*.12,.77,.2),(s*.14,.66,-.08),(s*.11,.45,-.14)],[.024,.028,.034,.038,.03],BLK,k=8)
    tube([(s*.03,.84,.54),(s*.09,.68,.38),(s*.1,.3,.24),(s*.11,.27,-.05),(s*.11,.45,-.14)],.019,BLK)
    tube([(s*.13,.7,-.08),(s*.1,.79,-.3),(s*.06,.8,-.75)],.018,BLK)
    tube([(s*.12,.43,-.13),(s*.105,.375,-.68)],[.038,.025],ALU,k=8)
    loft_x=s*.125
    top=[(loft_x,.745,-.33),(loft_x,.705,-.23),(loft_x,.66,-.14)]; bot=[(loft_x,.66,-.33),(loft_x,.575,-.24),(loft_x,.59,-.14)]
    grid([bot,[(s*.14,(a[1]+b[1])/2,a[2]) for a,b in zip(top,bot)],top],('222a30',.5,.4),'root',False)
    tube([(s*.11,.34,.0),(s*.19,.33,.04)],.012,ALU); tube([(s*.18,.33,.04),(s*.28,.33,.04)],.02,RUB)
tube([(0,.45,-.2),(0,.75,-.3)],.024,CHR)
tube([(.038*np.cos(a),.49+a*.0075,-.212-a*.0025+.038*np.sin(a)) for a in np.linspace(0,31,100)],.008,RED,k=6)
# ---- mesin: crankcase, silinder bersirip, head, knalpot
loft([(-.14,.39,.07,.07),(-.07,.4,.11,.12),(.1,.39,.11,.11),(.21,.38,.07,.075)],('2b2d30',1,.6),e=.75)
for s in (-1,1):
    cyl((s*.12,.39,.04 if s>0 else -.02),(1,0,0),.105,.04,ALU,k=32,bev=.012); cyl((s*.145,.39,.04 if s>0 else -.02),(1,0,0),.06,.014,CHR,k=32)
    for i in range(6): a=i*1.0472; cyl((s*.143,.39+.087*np.sin(a),(.04 if s>0 else -.02)+.087*np.cos(a)),(1,0,0),.009,.014,CHR,k=8,bev=.002)
axis=unit(V(0,1,.3))
for i in range(11):
    r=.105 if i<8 else .09; cyl(V(0,.48,.1)+axis*i*.022,axis,r,.009,ALU,k=16,bev=.002)
cyl(V(0,.48,.1)+axis*.11,axis,.065,.23,('2b2d30',1,.6)); cyl(V(0,.48,.1)+axis*.255,axis,.075,.045,BLK,bev=.012)
tube([(0,.63,.23),(.08,.6,.32),(.16,.46,.36),(.17,.29,.29),(.17,.23,.1),(.18,.245,-.2),(.2,.33,-.45)],.026,CHR,k=14)
tube([(.2,.33,-.44),(.21,.36,-.53),(.23,.43,-.82),(.235,.445,-.87)],[.03,.052,.052,.045],('3a3c40',1,.4),k=20)
cyl((.237,.449,-.885),(.03,.18,-1),.047,.03,CHR); cyl((.238,.452,-.902),(.03,.18,-1),.028,.01,RUB)
tube([(-.04,.66,.13),(-.1,.68,.03),(-.11,.67,-.08)],[.025,.05,.055],BLK)
# ---- rantai + gir
cyl((-.165,.4,-.12),(1,0,0),.05,.015,ALU); tube([(-.11,.4,-.12),(-.165,.4,-.12)],.016,BLK)
for y0,y1 in ((.45,.475),(.35,.275)):
    for i in range(30):
        a=V(-.165,y0,-.12); b=V(-.165,y1,-.68); tube([a+(b-a)*i/30,a+(b-a)*(i+.65)/30],.008,('55575b',1,.4),k=6)
cyl((-.11,.375,-.68),(1,0,0),.02,.11,ALU,'bw'); ring((-.165,.375,-.68),.09,.012,ALU,'bw',.3)
# ---- detail stang
F='front'
for s in (-1,1):
    for i in range(7): x=.385+i*.014; cyl((s*x,1.11,.444-i*.0007),(1,0,0),.0245,.005,BLK,F,k=16,bev=.001)
    cyl((s*.33,1.112,.45),(1,0,0),.028,.05,BLK,F)
    for dy,c in ((.028,RED if s<0 else AMB),(0,LED),(-.02,AMB)): cyl((s*.33,1.112+dy,.424),(0,0,1),.007,.01,c,F,k=10,bev=.001)
    cyl((s*.34,1.12,.475),(0,1,0),.016,.03,ALU,F); tube([(s*.47,1.1,.5),(s*.485,1.099,.498)],.01,ALU,F)
    cyl((s*.07,1.06,.513),(0,1,0),.022,.055,ALU,F)
    for x in (.052,.088): cyl((s*x,1.09,.513),(0,1,0),.006,.008,CHR,F,k=6,bev=.001)
    cyl((s*.11,1.066,.515),(0,1,0),.012,.008,CHR,F,k=6,bev=.001)
    tube([(s*.31,1.108,.475),(s*.2,1.06,.58),(s*.09,.98,.6),(s*.06,.86,.6)],.005,BLK,F,6)
cyl((-.27,1.15,.48),(0,1,0),.028,.035,BLK,F); cyl((-.27,1.17,.48),(0,1,0),.03,.006,ALU,F)
tube([(-.14,1.04,.515),(0,1.045,.515),(.14,1.04,.515)],.02,ALU,F)
# speedometer analog besar (angka & jarum dibuat scripts/spion.gd)
c=V(0,1.17,.53); nv=V(0,.6,-.8); up=V(0,.8,.6); rt=V(-1,0,0)
cyl(c-nv*.022,nv,.088,.044,BLK,F,k=48,bev=.012)
tube([c+nv*.003+(rt*np.cos(a)+up*np.sin(a))*.084 for a in np.linspace(0,6.2832,49)],.006,CHR,F,smooth=False)
cyl(c+nv*.001,nv,.079,.004,('101113',0,.9),F,k=48,bev=.001)
for x in (-.05,.05): tube([(x,1.075,.515),(x*.7,1.13,.56)],.008,BLK,F)
for s in (-1,1):  # kabel melengkung
    tube([(s*.33,1.125,.47),(s*.3,1.2,.56),(s*.2,1.17,.63),(s*.1,1.03,.63),(s*.06,.9,.6)],.006,BLK,F)
    tube([(s*.31,1.115,.43),(s*.22,1.13,.56),(s*.14,.99,.6),(s*.12,.8,.6)],.005,BLK,F)
# ---- tangan bersarung (hanya orang pertama)
G='tangan'; SKIN=('2b2320',0,.9); JKT=('3d4a5c',0,.9)
for s in (-1,1):
    tube([(s*.395,1.112,.442),(s*.455,1.111,.44)],.034,SKIN,G,16)
    for i in range(4):
        x=s*(.398+i*.019); tube([(x,1.14,.425),(x,1.148,.455),(x,1.118,.478),(x,1.085,.462)],.0095,SKIN,G,8)
    tube([(s*.39,1.11,.43),(s*.385,1.085,.445),(s*.4,1.08,.47)],.012,SKIN,G,8)
    tube([(s*.425,1.135,.43),(s*.39,1.15,.38),(s*.37,1.15,.34)],[.028,.034,.03],SKIN,G,14)
    tube([(s*.372,1.15,.35),(s*.35,1.15,.3),(s*.29,1.15,.08)],[.036,.043,.056],JKT,G,16)
    cyl((s*.365,1.15,.335),(-s*.3,0,-1),.041,.025,BLK,G)
# ---- detail tambahan
ST=('d9b36a',0,.7)
for s in (-1,1):
    # baut mesin & pelat mur as roda
    for z,y in ((-.12,.33),(-.11,.47),(.18,.34),(.18,.43),(.05,.285)): cyl((s*.108,y,z),(1,0,0),.009,.02,CHR,k=6,bev=.001)
    cyl((s*.14,.375,.75),(1,0,0),.017,.018,CHR,'front',k=6); cyl((s*.135,.375,-.68),(1,0,0),.02,.022,CHR,k=6)
    # karet pelindung garpu (gaiter)
    top=V(s*.11,1.045,.515); ax=V(s*.11,.375,.75); dr=unit(top-ax)
    for i in range(9): cyl(ax+dr*(.2+i*.012),dr,.033 if i%2 else .028,.011,RUB,'front')
    # braket lampu, bantalan lutut, garis emas tangki, piping jok
    tube([(s*.1,.9,.65),(s*.125,.93,.6),(s*.11,.98,.54)],.007,CHR,'front')
    grid([[V(s*(w*(1-abs(q)**2.5)**.4+.007),y+h*q,z) for q in np.linspace(-.55,.05,6)] for z,y,w,h in spline(tank[1:4],6)],('5a3320',0,.8),'root',False)
    tube([(s*(w*(1-.35**2.5)**.4+.003),y+h*.35,z) for z,y,w,h in tank[1:-1]],.0022,GLD,k=6)
    tube([(s*.122,.868,-.6),(s*.119,.86,-.3),(s*.1,.862,-.17),(s*.072,.868,-.12)],.004,ST,k=8)
    # gesper & jahitan tas
    for z in (-.71,-.55):
        for dy in (.735,.62): tube([(s*.345,dy,z-.014),(s*.345,dy+.022,z-.014),(s*.345,dy+.022,z+.014),(s*.345,dy,z+.014),(s*.345,dy,z-.014)],.0028,CHR,k=6,smooth=False)
    for i in range(11): z=-.74+i*.022; tube([(s*.329,.585,z),(s*.329,.585,z+.011)],.0022,ST,k=4)
# busi + kabel, pod filter udara, klem knalpot
cyl((.085,.69,.16),(1,0,0),.012,.04,('e9e6dd',0,.4)); cyl((.112,.69,.16),(1,0,0),.015,.022,RUB)
tube([(.12,.69,.16),(.14,.73,.19),(.1,.78,.22),(.04,.8,.27)],.006,RUB)
tube([(-.11,.67,-.08),(-.15,.68,-.11),(-.2,.68,-.11)],.028,BLK)
cyl((-.235,.68,-.11),(1,0,0),.052,.08,('8a1f1a',0,.9))
for i in range(5): cyl((-.205-i*.015,.68,-.11),(1,0,0),.056,.005,ALU,bev=.001)
cyl((-.282,.68,-.11),(1,0,0),.044,.012,CHR)
for p,d,r in (((.2,.338,-.458),(.02,.16,-1),.033),((.218,.384,-.6),(.1,.24,-1),.057),((.231,.436,-.84),(.07,.2,-1),.057)): cyl(p,d,r,.016,CHR)
# tuas gigi, pedal rem, standar samping
tube([(-.165,.34,-.01),(-.2,.315,.08),(-.2,.31,.17)],.009,ALU); cyl((-.22,.31,.17),(1,0,0),.013,.05,RUB)
tube([(.17,.34,-.04),(.205,.315,.07),(.21,.31,.16)],.01,BLK); cyl((.228,.31,.17),(1,0,0),.015,.045,ALU)
tube([(-.12,.3,-.08),(-.19,.25,-.14),(-.2,.215,-.4)],.014,BLK); cyl((-.2,.212,-.42),(0,1,0),.026,.01,BLK); tube([(-.13,.29,-.09),(-.185,.245,-.25)],.004,CHR)
# selang rem, pentil ban, klakson
tube([(-.27,1.14,.48),(-.18,1.12,.6),(-.13,.9,.63),(-.125,.68,.68),(-.095,.5,.66)],.006,('33363a',.5,.4),'front')
for G,z in (('fw',.75),('bw',-.68)): tube([(0,.375+.25,z),(0,.375+.215,z)],.006,CHR,G,k=8)
cyl((0,.78,.55),(0,0,1),.042,.028,BLK,'front'); cyl((0,.78,.567),(0,0,1),.03,.008,CHR,'front')
# speedometer: garis skala & lampu indikator
for i in range(33):
    a=np.radians(225-i*8.4375); q=rt*np.cos(a)+up*np.sin(a); big=i%4==0
    tube([c+nv*.005+q*(.067 if big else .072),c+nv*.005+q*.077],.0016 if big else .0009,LED,F,k=4)
for x,col in ((-.022,('35c46a',0,.3)),(0,AMB),(.022,('3a7bd5',0,.3))): cyl(c+nv*.005-up*.058+rt*x,nv,.0065,.004,col,F,k=16,bev=.001)
# sarung tangan: pelindung buku jari & manset
for s in (-1,1):
    tube([(s*.398,1.149,.452),(s*.455,1.149,.45)],.008,('111111',0,.5),'tangan')
    cyl((s*.368,1.15,.34),(-s*.3,0,-1),.045,.012,('20242c',0,.9),'tangan')
# ---- pasang: pertahankan rider, speedometer (needle)
def find(nm): return next(i for i,x in enumerate(N) if x.get('name')==nm)
def has(i,t): return i==t or any(has(c,t) for c in N[i].get('children',[]))
nd=find('needle'); f=find('front'); fw=find('fw'); bw=find('bw'); rd=find('rider')
gauge=[c for c in N[f]['children'] if has(c,nd)]
root=next(i for i,x in enumerate(N) if rd in x.get('children',[]))
N[fw]['children']=OUT['fw']; N[bw]['children']=OUT['bw']; N.append({'name':'tangan','children':OUT['tangan']}); N[f]['children']=[fw,len(N)-1]+OUT['front']
N[root]['children']=[f,bw,rd]+OUT['root']
# buang node & mesh lama yang tak terpakai
keep=[]
def walk(i):
    keep.append(i); [walk(c) for c in N[i].get('children',[])]
for i in J['scenes'][0]['nodes']: walk(i)
new={o:k for k,o in enumerate(keep)}; M=[]; A=[]; BV=[]; C=bytearray(); am={}
def ga(i):
    if i not in am:
        a=dict(J['accessors'][i]); v=dict(J['bufferViews'][a['bufferView']]); o=v.get('byteOffset',0)
        while len(C)%4: C.append(0)
        v['byteOffset']=len(C); C.extend(B[o:o+v['byteLength']]); a['bufferView']=len(BV); BV.append(v); am[i]=len(A); A.append(a)
    return am[i]
nodes=[]
for o in keep:
    x=dict(N[o])
    if 'children' in x: x['children']=[new[c] for c in x['children']]
    if 'mesh' in x:
        m=json.loads(json.dumps(J['meshes'][x['mesh']]))
        for p in m['primitives']:
            p['attributes']={k:ga(v) for k,v in p['attributes'].items()}
            if 'indices' in p: p['indices']=ga(p['indices'])
        x['mesh']=len(M); M.append(m)
    nodes.append(x)
for im in J.get('images',[]):
    if 'bufferView' in im:
        v=dict(J['bufferViews'][im['bufferView']]); o=v.get('byteOffset',0)
        while len(C)%4: C.append(0)
        v['byteOffset']=len(C); C.extend(B[o:o+v['byteLength']]); im['bufferView']=len(BV); BV.append(v)
J.update(nodes=nodes,meshes=M,accessors=A,bufferViews=BV,buffers=[{'byteLength':len(C)}]); J['scenes'][0]['nodes']=[new[i] for i in J['scenes'][0]['nodes']]
s=json.dumps(J).encode(); s+=b' '*(-len(s)%4); C+=bytes(-len(C)%4)
open(P,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(s)+len(C))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(C),b'BIN\0')+C)
# pratinjau tampak samping (tanpa pengendara)
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt; from matplotlib.collections import PolyCollection
col={v:k for k,v in MAT.items()}; T=[]; F=[]
L=unit(V(1,.8,.3))
for t,c,G in TRI:
    if G=='tangan': continue
    nn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-12
    rgb=np.array([int(c[i:i+2],16)/255 for i in (0,2,4)])
    T+=list(t); F+=list(np.clip(rgb*(.5+.7*abs(nn@L))[:,None],0,1))
T=np.array(T); o=np.argsort(T[:,:,0].mean(1)); fig=plt.figure(figsize=(12,8),dpi=130); ax=fig.add_axes([0,0,1,1])
ax.add_collection(PolyCollection(T[o][:,:,[2,1]],facecolors=np.array(F)[o],edgecolors='face',linewidths=.2))
ax.set_xlim(-1.15,1.2); ax.set_ylim(-.05,1.4); ax.set_aspect('equal'); ax.axis('off'); fig.savefig('/home/claude/motor_preview.png',facecolor='#d9d5cc')
print(len(T),'segitiga',len(C)//1024,'KB')
# pratinjau orang pertama (perspektif)
eye=V(0,1.56,-.02); f=unit(V(0,-np.sin(.3),np.cos(.3))); u=V(0,np.cos(.3),np.sin(.3))
T=np.concatenate([t for t,c,G in TRI]); F=[]
for t,c,G in TRI:
    nn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-12
    F+=list(np.clip(np.array([int(c[i:i+2],16)/255 for i in (0,2,4)])*(.5+.7*abs(nn@L))[:,None],0,1))
q=T-eye; z=q@f; ok=(z>.08).all(1); xy=np.stack([-q[:,:,0]/z,(q@u)/z],2)
o=np.argsort(-np.linalg.norm(q.mean(1),axis=1)); o=o[ok[o]]
fig=plt.figure(figsize=(12,6),dpi=110); ax=fig.add_axes([0,0,1,1]); ax.add_collection(PolyCollection(xy[o],facecolors=np.array(F)[o],edgecolors='face',linewidths=.2))
ax.set_xlim(-1.45,1.45); ax.set_ylim(-.73,.73); ax.axis('off'); fig.savefig('/home/claude/fp_preview.png',facecolor='#b9c7cf')
