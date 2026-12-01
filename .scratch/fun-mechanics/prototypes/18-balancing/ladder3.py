# Long ladder up to about 200 wpm. Words min(Stage+2,12); Mini/Boss Words up to 14; Boss list min(15, 4+Stage);
# Mini-bosses round(pace/8); Enemy speed +0.025 per Stage, at most 1.4; Stage length 35 s growing 5 s, then held.
exec(open('ladder.py').read().split("for name,pace,spd in")[0])
s=src
for old,new in (("L=s+2;","L=min(s+2,12);"),("range(4+s)","range(min(15,4+s))"),
                ("dur=stage_len+(warm if s==1 else 0)","dur=LEN[s-1]"),
                ("def mk(words,kind,sp=1.0):\n","def mk(words,kind):\n            sp=min(1.4,1+0.025*(s-1))\n"),
                ("sp=min(1.0,(d-cd)","sp=min(sp,(d-cd)")):
    assert old in s,old; s=s.replace(old,new)
s="LEN=[]\n"+s
exec(s)
CAP[0]=14
A=[20,27,34,41,48,55,62,70,78,86,95,105,116,128,142,158,178,200]
B=list(range(20,201,10))
for name,pace in (("A: +7 to 70, then about +11% a Stage",A),("B: +10 every Stage",B)):
    for hold in (70,55):
        PACE[:]=pace; LEN[:]=[min(hold,35+5*i) for i in range(len(pace))]
        print(f"{name}: {len(pace)} Stages, length held at {hold} s")
        for v in (20,40,60,80,100,150,200,250):
            R=[run(v,seed=i,comfy=1,stage_len=55,count_all=True,extra=3,warm=0) for i in range(40)]
            w=[x for x in R if x['win']]
            reach=st.median_low([len(pace) if x['win'] else x['stage'] for x in R])
            easy=st.mean(sum(t[1] for t in x['stats'] if PACE[t[0]-1]<v/2) for x in R)/60
            peak=max([t[2] for x in R for t in x['stats']] or [0])
            print(f"  {v:>3} wpm: ends Stage {reach:>2}, beats it {len(w)*2.5:>3.0f}%, Round {st.mean(x['t'] for x in R)/60:4.1f} min, under half speed {easy:3.1f} min, peak {peak}")
