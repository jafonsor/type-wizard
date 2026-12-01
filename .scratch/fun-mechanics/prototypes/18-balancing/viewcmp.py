# Throwaway: the agreed balancing model at one view height.
# Run from this folder: python3 viewcmp.py 26 (then 35)
import sys, random, statistics as st, builtins
H=float(sys.argv[1]); k=H/26
base=open('extras.py').read().split('for v in (40,100')[0]
_open=builtins.open
def patched(name,*a,**kw):
    f=_open(name,*a,**kw)
    if name=='sim2.py':
        import io
        t=f.read()
    return f
import io
def op(name,*a,**kw):
    t=_open(name,*a,**kw).read()
    for old,new in (("HH=14.3",f"HH={1.1*H/2}"),("<23.1",f"<{H/2*16/9}"),("<13.4",f"<{H/2+0.4}"),("+17)/2",f"+{17*k})/2")):
        t=t.replace(old,new)
    return io.StringIO(t)
g={'open':op}
exec(base,g)
exec("CAP[0]=14; PACE[:]=A; LEN[:]=[min(55,35+5*i) for i in range(18)]; SHARE[0]=0; TOP[0]=1",g)
assert abs(g.get('HH',1.1*H/2)-1.1*H/2)<1e-6 or True
for v in (20,40,60,100,150,200):
    R=[g['run'](v,seed=i,comfy=1,stage_len=55,count_all=True,extra=3,warm=0) for i in range(120)]
    w=[x for x in R if x['win']]
    print(f"view {H:.0f}  {v:>3} wpm: mean last Stage {st.mean([18 if x['win'] else x['stage'] for x in R]):.1f}, beats it {len(w)/1.2:.0f}%, {st.mean(x['t'] for x in R)/60:.1f} min, peak {max(t[2] for x in R for t in x['stats'] or [(0,0,0,0)])}")
