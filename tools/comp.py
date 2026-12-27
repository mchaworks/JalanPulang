import numpy as np
def comps(t):
    k=np.round(t.reshape(-1,3),4);_,i=np.unique(k,axis=0,return_inverse=True);i=i.reshape(-1,3)
    p=np.arange(i.max()+1)
    def f(a):
        while p[a]!=a: p[a]=p[p[a]];a=p[a]
        return a
    for a,b,c in i: p[f(b)]=f(a);p[f(c)]=f(a)
    r=np.array([f(a) for a in i[:,0]])
    return [np.where(r==x)[0] for x in np.unique(r)]
