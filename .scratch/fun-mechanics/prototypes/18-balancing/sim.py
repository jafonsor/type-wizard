# Throwaway Round model: nearest-first typist, no Upgrades/Powers/Comets/Bombs, no Typos.
import math, random, statistics as st
HH=14.3; HW=HH*16/9
def spawn_d(a,n,w=1.0,h=1.0):
    def clear(dy,rw,rh):
        c=abs(math.cos(a)); s=math.sin(a)
        side=(HW+rw/2)/c if c>1e-9 else 1e9
        tb=(HH+rh/2-(dy if s>0 else -dy))/abs(s) if abs(s)>1e-9 else 1e9
        return min(side,tb)
    return max(clear(0,w,h),clear(-1.25,0.54*n,0.9))
def wlen(L,extra,rng):
    if rng.random()>=0.7 or L>=10: return L
    return min(10, L+rng.randint(1,extra)) if extra else rng.randint(L+1,10)
def run(r, stage_len, count_all, extra, seed, comfy=40, warm=30, lives=3, margin=1.3, minis=5):
    rng=random.Random(seed); v=r*comfy/12; t=0; lost=0; stats=[]; letters_mb=0; letters=0
    for s in range(1,7):
        L=s+2; dur=stage_len+(warm if s==1 else 0)
        E=[]; ts=0; nxt=0; mb=[dur*(i+0.5)/minis for i in range(minis)]; boss=False; cur=None; prog=0; grace=0; st0=t; peak=0
        def share(x):
            if s==1 and x<warm: return 0.65
            u=(x-(warm if s==1 else 0))/stage_len
            # each Stage climbs, the next starts a little below
            lo=0.65+(s-1)*0.12; hi=min(1.30,lo+0.17)
            return lo+(hi-lo)*min(1,u)
        def mk(words,kind,sp=1.0):
            a=rng.uniform(0,2*math.pi)
            wd,hg,cd={'o':(1,1,1.1),'m':(2.3,1.6,1.6),'b':(3.9,3.4,2.4)}[kind]
            d=spawn_d(a,words[0],wd,hg)
            if kind!='o':
                tt=sum(words)*12/(share(ts)*comfy)*margin
                sp=min(1.0,(d-cd)/max(tt,1e-6))
            return dict(d=d,w=list(words),c=cd,sp=sp,k=kind)
        while True:
            dt=0.05; t+=dt; ts+=dt; grace=max(0,grace-dt); nxt-=dt
            tgt=share(ts)*comfy/12
            if ts<dur:
                if mb and ts>=mb[0]:
                    mb.pop(0); w=[wlen(L,extra,rng) for _ in range(2)]; E.append(mk(w,'m')); letters_mb+=sum(w); letters+=sum(w)
                    if count_all: nxt+=sum(w)/tgt
                if nxt<=0:
                    E.append(mk([L],'o')); letters+=L; nxt+=L/tgt
            elif not boss and nxt<=0:
                w=[wlen(L,extra,rng) for _ in range(4+s)]; E.append(mk(w,'b')); boss=True; letters_mb+=sum(w); letters+=sum(w)
            for e in E:
                e['d']=max(e['c'],e['d']-e['sp']*dt)
            if grace<=0:
                hit=[e for e in E if e['d']<=e['c']+1e-6]
                if hit:
                    lost+=1; grace=2
                    for e in hit:
                        if e['k']!='o': e['d']=(e['d']+17)/2
                    if lost>=lives: return dict(win=False,stage=s,t=t,lost=lost,stats=stats)
            peak=max(peak,len(E))
            if cur is None or cur not in E:
                vis=[e for e in E if e['d']<=16.5]
                if vis: cur=min(vis,key=lambda e:e['d']); prog=0
            if cur is not None and cur in E:
                prog+=v*dt
                if prog>=cur['w'][0]:
                    prog-=cur['w'][0]; cur['w'].pop(0)
                    if not cur['w']: E.remove(cur)
                    cur=None; 
            if boss and not E: break
        stats.append((s,round(t-st0),peak,lost))
    return dict(win=True,t=t,lost=lost,stats=stats,mbshare=letters_mb/letters,letters=letters)
def summ(label,**kw):
    for r in (0.8,0.9,1.0,1.15,1.3):
        R=[run(r,seed=i,**kw) for i in range(60)]
        w=[x for x in R if x['win']]
        out=f"{label} typist {int(r*100):>3}%: wins {len(w):>2}/60"
        if w:
            out+=f"  winning Round {st.mean(x['t'] for x in w)/60:.1f} min, Lives lost {st.mean(x['lost'] for x in w):.1f}, boss+mini letters {st.mean(x['mbshare'] for x in w):.0%}"
        l=[x for x in R if not x['win']]
        if l: out+=f"  | losses in Stage {st.median(x['stage'] for x in l)}"
        print(out)
for sl in (75,55):
  for ca in (False,True):
    for ex in (0,3):
        summ(f"len {sl} {'all-letters' if ca else 'ordinary-only'} {'+1..3' if ex else 'any<=10'} |",stage_len=sl,count_all=ca,extra=ex)
    print()
