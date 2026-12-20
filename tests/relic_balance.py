"""python3 tests/relic_balance.py /tmp/boards.jsonl > /tmp/balance.csv
Paired sensitivity test, not a prediction of real players' win rates."""
import collections, csv, json, random, sys
from statistics import mean, stdev

OLD = "fire shock lucky coin vital recycle".split()
NEW = "fire shock lucky coin pearl shield gear feather hourglass bounty book twin".split()
boards = collections.defaultdict(list)
for line in open(sys.argv[1]):
    stage, need, outcomes = json.loads(line)
    boards[stage].append((need, outcomes))
assert len(boards)==27 and all(len(boards[i])==6 for i in range(1,28))
N = 4000

def run(pool, preset, tune, error, tape, draw_rate=.07, retry_chance=.5):
    owned=set(preset)
    hp=maximum=8 if 'vital' in owned else 5
    hand, coins, stage = 9,0,1
    phoenix = False
    shield_lap = pearl_lap = -1
    retries = free = bonus = shortages = blocked = 0
    acquired = {}
    def reward(r, shop):
        nonlocal hp, maximum, hand
        left=[k for k in pool if k not in owned]
        offer=r[0]<draw_rate and left and len(owned)<6
        slots=3+int('lucky' in owned)-int(bool(offer))
        weights={5:40,3:25,-3:15,2:6}
        if hp<maximum: weights[0]=8
        picks=[]
        for j in range(slots):
            roll=r[2+j]*sum(weights.values())
            for key,w in weights.items():
                roll-=w
                if roll<0: break
            del weights[key]
            picks.append(abs(key))
        if offer and not shop:
            k=left[int(r[1]*len(left))]
            owned.add(k)
            acquired[k]=turn
            if k=='vital':
                hp+=3
                maximum+=3
        elif not shop and hp<=2 and 0 in picks:
            hp=min(maximum,hp+3)
        else:
            hand+=max(picks)
    for turn, rand in enumerate(tape):
        if stage>27: break
        boss=stage%9==0
        need, variants=boards[stage][int(rand[0]*6)]
        data=variants[int('fire' in owned)+2*int('shock' in owned)]
        if hand<2: hand+=2
        hand=max(hand,8 if boss else 4 if stage%9 in (1,2) else 0)
        for j in range(6):
            if hand>=need or coins<4: break
            coins-=4
            reward(rand[13+6*j:19+6*j],True)
        # Fixed-board replay. Keep going on shortages and report their frequency.
        shortages+=int(hand<need)
        def due(k):
            return k in owned and (turn-acquired.get(k,-1))%3==0
        def attempt(i):
            miss = rand[i]<error
            if i==1 and due('book') and rand[5]<.5: miss=False
            return data[1+int(rand[i+1]*(len(data)-1)) if miss else 0]
        hit=attempt(1)
        if hit[0] and (due('hourglass') or (coins>=3 and rand[6]<retry_chance)):
            if due('hourglass'): free+=1
            else: coins-=3
            retries+=1
            hit=attempt(3)
        loss,kills,alive,water,falls,used,special=hit
        hand=max(0, hand-used)
        hand+=int(('recycle' in owned and falls>0) or ('twin' in owned and special))
        extra=int('coin' in owned)+int('gear' in owned and falls>=8)+2*int('bounty' in owned and kills>=3)
        coins+=kills+2*int(loss==0)+extra
        bonus+=extra
        lap=(stage-1)//9
        if water and 'pearl' in owned and hp<maximum and (tune!=2 or lap!=pearl_lap):
            hp+=1
            pearl_lap=lap
        if 'shield' in owned and loss and (not tune or loss>=2) and (tune!=2 or lap!=shield_lap):
            shield_lap=lap
            blocked+=1
            loss-=1
        hp-=loss
        if hp<=0 and 'feather' in owned and not phoenix:
            hp=1 if tune==2 else 3
            phoenix=True
        if hp<=0: break
        if boss and not alive: hp=min(maximum,hp+2)
        if not alive: stage+=1
        if stage<=27: reward(rand[7:13],False)
    return [int(stage>9),int(stage>18),int(stage>27),stage-1,retries,free,bonus,blocked,int(shortages>0)]

def compare(error, scenarios, retry_chance=.5):
    data={key:[] for key in scenarios}
    rng=random.Random(6407)
    for _ in range(N):
        tape=[[rng.random() for j in range(49)] for k in range(42)]
        for key,(pool,preset,tune,rate) in scenarios.items():
            data[key].append(run(pool,preset,tune,error,tape,rate,retry_chance))
    base=data[next(iter(data))]
    for key,rows in data.items():
        means=[round(mean(v)*(100 if i in (0,1,2,8) else 1),3) for i,v in enumerate(zip(*rows))]
        diff=[a[1]-b[1] for a,b in zip(rows,base)]
        writer.writerow([error,key,*means,round(100*mean(diff),2),round(196*stdev(diff)/N**.5,2)])
    sys.stdout.flush()

writer=csv.writer(sys.stdout)
writer.writerow('error variant clear9_pct clear18_pct clear27_pct mean_passed retries free_retries bonus_coins blocked shortage_run_pct delta18_pp margin95_pp'.split())
for error in (.25,.45,.65):
    compare(error,dict(current=(OLD,[],False,.07), proposed=(NEW,[],False,.07), adjusted=(NEW,[],True,.07), limited=(NEW,[],2,.07)))
compare(.45,dict(no_relic=([],[],False,0),current_defense=([],['vital'],False,0),
    shield=([],['shield'],False,0),defense=([],['shield','pearl','feather'],False,0),
    adjusted_defense=([],['shield','pearl','feather'],True,0),
    pearl=([],['pearl'],False,0),feather=([],['feather'],False,0),
    limited_defense=([],['shield','pearl','feather'],2,0),
    economy=([],['coin','gear','bounty'],False,0),
    combined=([],['shield','pearl','feather','coin','gear','bounty'],False,0),
    adjusted_combined=([],['shield','pearl','feather','coin','gear','bounty'],True,0)))

compare(.45,dict(current_retry=(OLD,[],False,.07), proposed_retry=(NEW,[],False,.07),limited_retry=(NEW,[],2,.07)),1.0)
