# Ladder A. Mini-bosses 1/3 of each Stage's letters. From Stage 11, ordinary Enemies with a random 3-12 letter Word.
exec(open('ladder3.py').read().split("for name,pace in")[0])
s=s.replace("minis=max(2,round(PACE[s-1]/8));",
  "ln=min(s+2,12); budget=PACE[s-1]/12*LEN[s-1]; minis=max(2,round(budget/3/(2*min(ln+1.4,13.3))));")
old="E.append(mk([L],'o')); letters+=L; nxt+=L/tgt"
assert old in s
s=s.replace(old,"""n=L
                    if s>=11 and rng.random()<SHARE[0]: n=rng.randint(3,12)
                    E.append(mk([n],'o')); letters+=n; nxt+=n/tgt
                if s>=11 and TOP[0]:
                    top[0]-=dt
                    if top[0]<=0:
                        n=rng.randint(3,12); E.append(mk([n],'o')); top[0]+=n/(TOP[0]*tgt)""")
s=s.replace("boss=False; cur=None;","boss=False; top=[1.0]; cur=None;")
s="SHARE=[0]\nTOP=[0]\n"+s
exec(s)
CAP[0]=14; PACE[:]=A; LEN[:]=[min(55,35+5*i) for i in range(18)]
for label,sh,top in (("none",0,0),("half of ordinary spawns, within the pace",0.5,0),("all ordinary spawns, within the pace",1.0,0),
                     ("on top of the pace, +15% letters",0,0.15),("on top of the pace, +30% letters",0,0.30)):
    SHARE[0]=sh; TOP[0]=top; print(label)
    for v in (40,100,120,150,180,200):
        R=[run(v,seed=i,comfy=1,stage_len=55,count_all=True,extra=3,warm=0) for i in range(80)]
        w=[x for x in R if x['win']]
        reach=st.mean([18 if x['win'] else x['stage'] for x in R])
        peak=max(t[2] for x in R for t in x['stats'] or [(0,0,0,0)])
        print(f"  {v:>3} wpm: ends Stage {reach:4.1f}, beats it {len(w)/.8:>3.0f}%, peak {peak}")
print([max(2,round(A[i]/12*LEN[i]/3/(2*min(min(i+3,12)+1.4,13.3)))) for i in range(18)])
