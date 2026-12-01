# Throwaway. The agreed ladder with Extra Enemies on top of the pace (+4% letters per Stage from Stage 11).
# Run from this folder: python3 extras.py
src=open('randlen.py').read().split('for label,sh,top in')[0]
src=src.replace("top[0]+=n/(TOP[0]*tgt)","top[0]+=n/(0.04*(s-10)*tgt)")
exec(src)
CAP[0]=14; PACE[:]=A; LEN[:]=[min(55,35+5*i) for i in range(18)]; SHARE[0]=0; TOP[0]=1
for v in (40,100,150,200,220,240):
    R=[run(v,seed=i,comfy=1,stage_len=55,count_all=True,extra=3,warm=0) for i in range(80)]
    w=[x for x in R if x['win']]
    print(f"{v} wpm: mean last Stage {st.mean([18 if x['win'] else x['stage'] for x in R]):.1f}, beats it {len(w)/.8:.0f}%, {st.mean(x['t'] for x in R)/60:.1f} min")
