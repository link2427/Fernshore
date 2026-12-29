"""Makes game/art/hide.png, our own reptile hide, tileable: rg = slope, b = height, a = one shade per scale.
blender -b -P tools/hide/make.py -- game/art/hide.png"""
import numpy as np, sys
N=1024; r=np.random.default_rng(7)
y,x=np.mgrid[0:N,0:N]/N
def noise(g,seed):
    q=np.random.default_rng(seed).random((g,g)); X=x*g; Y=y*g; i=X.astype(int); j=Y.astype(int); u=X-i; v=Y-j
    u=u*u*u*(u*(u*6-15)+10); v=v*v*v*(v*(v*6-15)+10); a=lambda m,n:q[(j+n)%g,(i+m)%g]
    return (a(0,0)*(1-u)+a(1,0)*u)*(1-v)+(a(0,1)*(1-u)+a(1,1)*u)*v
def fbm(g,seed,o=4): return sum(noise(g*2**k,seed+k)*.5**k for k in range(o))/sum(.5**k for k in range(o))
wx=x+.018*(fbm(5,50)-.5)*2; wy=y+.018*(fbm(5,60)-.5)*2
def cells(g,seed):
    q=np.random.default_rng(seed); px=q.random((g,g)); py=q.random((g,g)); sh=q.random((g,g))
    X=(wx%1)*g; Y=(wy%1)*g; i=X.astype(int); j=Y.astype(int)
    f1=np.full(x.shape,9.); f2=f1.copy(); s=np.zeros(x.shape)
    for m in range(-2,3):
        for n in range(-2,3):
            a=(i+m)%g; b=(j+n)%g
            d=np.hypot(i+m+.15+.7*px[b,a]-X, j+n+.15+.7*py[b,a]-Y)
            c=d<f1; f2=np.where(c,f1,np.minimum(f2,d)); s=np.where(c,sh[b,a],s); f1=np.where(c,d,f1)
    e=f2-f1; dome=np.clip(e/.38,0,1); return dome**.55*(1-.35*np.clip(f1,0,1)), s, e
bh,bs,be=cells(26,1); sh_,ss,se=cells(64,2)
pick=np.clip((fbm(4,20)-.47)/.07,0,1); pick=pick*pick*(3-2*pick)      # big scutes among small ones
h=(.72*sh_)*(1-pick)+(1.0*bh+.10*sh_*bh)*pick; shade=ss*(1-pick)+bs*pick
ridge=lambda g,s:1-np.abs(2*fbm(g,s,3)-1)      # crease network
cr=np.clip((ridge(6,30)-.90)/.10,0,1)**1.5+.6*np.clip((ridge(13,40)-.91)/.09,0,1)**1.5
h=h-.75*np.clip(cr,0,1)+.16*(fbm(9,70)-.5)+.10*(noise(256,80)-.5)
h=(h-h.min())/(h.max()-h.min())
gx=(np.roll(h,-1,1)-np.roll(h,1,1))/2; gy=(np.roll(h,-1,0)-np.roll(h,1,0))/2
k=4.0
out=np.stack([np.clip(.5+gx*k,0,1),np.clip(.5+gy*k,0,1),h,.15+.85*shade],-1)
print('clip',(np.abs(gx*k)>.5).mean(),'mean h',h.mean())
import OpenImageIO as o
im=o.ImageBuf(o.ImageSpec(N,N,4,'uint8')); im.set_pixels(o.ROI(0,N,0,N,0,1,0,4),out.astype(np.float32)); im.write(sys.argv[sys.argv.index('--')+1])
