# Fixed ladder: each Stage has its own pace in wpm, no Comfortable Pace. 55 s Stages, 3 Lives.
import math, statistics as st
src=open('sim2.py').read()
src=src.replace("for s in range(1,7):","for s in range(1,len(PACE)+1):")
src=src.replace("L=s+2;","L=s+2; minis=max(2,round(PACE[s-1]/8));")
a=src.index("            if s==1 and x<warm"); b=src.index("        def mk(")
src=src[:a]+"""            u=min(1,x/dur)
            return PACE[s-1]*(0.92+0.16*u)
"""+src[b:]
src=src.replace("L>=10","L>=CAP[0]").replace("min(10, L+","min(CAP[0], L+")
src="PACE=[]\nCAP=[10]\n"+src
exec(src)
for name,pace,spd in (("8 Stages, 20 to 90 wpm",[20,30,40,50,60,70,80,90],0),
                      ("10 Stages, 20 to 110 wpm",[20,30,40,50,60,70,80,90,100,110],0)):
    PACE[:]=pace; CAP[0]=len(pace)+2
    print(name, f"(Words 3 to {CAP[0]} letters)")
    for v in (20,30,40,50,60,80,100,120):
        R=[run(v,seed=i,comfy=1,stage_len=55,count_all=True,extra=3,warm=0) for i in range(100)]
        w=[x for x in R if x['win']]
        reach=st.median([len(pace) if x['win'] else x['stage'] for x in R])
        secs=st.mean(x['t'] for x in R)/60
        print(f"  {v:>3} wpm typist: beats it {len(w):>3}%, typically ends in Stage {reach}, Round {secs:.1f} min")
