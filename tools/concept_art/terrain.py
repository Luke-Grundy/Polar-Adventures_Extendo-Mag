import sys, numpy as np
from PIL import Image
from pal import P, h
OUT=sys.argv[1]; SEED=int(sys.argv[2]) if len(sys.argv)>2 else 7
# extra terrain ramps (dark -> light), proposed v1 terrain extension
T = {
 "water": ["#141d3f","#1a4a72","#2e86ab","#59b4d9"],
 "sand":  ["#6b4a3a","#a3714e","#d4a373","#ecd3a2"],
 "grass": ["#1f3a2e","#2f5a37","#4f7f3a","#86a84a"],
 "forest":["#142a24","#1f3a2e","#2f5a37","#4f7f3a"],
 "rock":  ["#262230","#433a4a","#6a5e6b","#9a8f96"],
 "snow":  ["#4a6fa5","#9cbde0","#c9def0","#ebf3fa"],
}
T={k:[np.array(h(c)) for c in v] for k,v in T.items()}
BIOME_ID={"water":0,"sand":1,"grass":2,"forest":3,"rock":4,"snow":5}
CTRL=[(26,74,114),(212,163,115),(79,127,58),(31,58,46),(106,94,107),(235,243,250)]
rng=np.random.default_rng(SEED)
N=256
def fbm(n, oct=6):
    out=np.zeros((n,n)); amp=1; tot=0
    for o in range(oct):
        f=2**(o+2)
        g=rng.standard_normal((f+1,f+1))
        img=Image.fromarray(((g-g.min())/(np.ptp(g))*255).astype(np.uint8)).resize((n,n),Image.BICUBIC)
        out+=amp*(np.asarray(img)/255.0); tot+=amp; amp*=0.5
    return out/tot
hgt=fbm(N)
ridge=1-np.abs(fbm(N,5)*2-1)
hgt=0.6*hgt+0.4*ridge**2
hgt=(hgt-hgt.min())/np.ptp(hgt)
hgt=hgt**1.6
moist=fbm(N,4)
gy,gx=np.gradient(hgt*60)
slope=np.hypot(gx,gy)
# light from upper-left
nx,ny,nz=-gx,-gy,np.ones_like(gx); l=np.array([-0.6,-0.6,0.55]); l/=np.linalg.norm(l)
shade=(nx*l[0]+ny*l[1]+nz*l[2])/np.sqrt(nx**2+ny**2+nz**2)
shade=(shade-shade.min())/np.ptp(shade)
b=np.full((N,N),2)
b[(moist>0.52)&(hgt<0.55)]=3
b[hgt<0.30]=1
b[hgt<0.26]=0
b[(slope>1.1)&(hgt>=0.26)]=4
b[(hgt>0.62)&(slope<=1.6)]=5
b[(hgt>0.75)]=5
names=list(BIOME_ID)
bay=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16
yy,xx=np.mgrid[0:N,0:N]
lv=shade*3 + (bay[yy%4,xx%4]-0.5)*0.9
lv=np.clip(np.round(lv),0,3).astype(int)
img=np.zeros((N,N,3),np.uint8); ctrl=np.zeros((N,N,3),np.uint8)
for name,i in BIOME_ID.items():
    m=b==i
    ramp=np.stack(T[name])
    L=lv if name!="water" else np.clip(1+(bay[yy%4,xx%4]>0.85).astype(int)+(hgt>0.24),0,3)
    img[m]=ramp[L[m]]
    ctrl[m]=CTRL[i]
# shoreline foam
edge=(b==0)&(np.roll(b,1,0)!=0)|(b==0)&(np.roll(b,1,1)!=0)
img[edge]=h("#a3e1f0")
Image.fromarray(img).resize((N*3,N*3),Image.NEAREST).save(f"{OUT}/terrain_shaded_{SEED}.png")
Image.fromarray(ctrl).resize((N*3,N*3),Image.NEAREST).save(f"{OUT}/terrain_control_{SEED}.png")
g=(hgt*255).astype(np.uint8); Image.fromarray(g).resize((N*3,N*3),Image.NEAREST).save(f"{OUT}/terrain_height_{SEED}.png")
# side by side sheet
s=Image.new("RGB",(N*3+16,N),h("#0b1026"))
s.paste(Image.fromarray(g).convert("RGB"),(0,0)); s.paste(Image.fromarray(ctrl),(N+8,0)); s.paste(Image.fromarray(img),(2*N+16,0))
s.resize((s.width*2,s.height*2),Image.NEAREST).save(f"{OUT}/terrain_pipeline_{SEED}.png")
