import sys,json,collections
s,out=sys.argv[1:3]; d=json.load(open(out,encoding='utf8')); R=d['result'] if isinstance(d,dict) else d
if isinstance(R,str): R=json.loads(R)
key=json.load(open(f'blind/{s}_key_private.json')); W=collections.Counter(); P=collections.defaultdict(list)
for i,r in enumerate(R):
    k=key[f'{s}{i+1}']; w=collections.Counter()
    for p in r['pairs']:
        a,b,c=k[p['a']-1],k[p['b']-1],k[p['better']-1]; w[c]+=1; W[c]+=1; P[tuple(sorted((a,b)))].append(c)
    print('reader',i+1,'order',k,dict(w.most_common()))
print('TOTAL of 15',W.most_common()); print({'-'.join(p):v for p,v in sorted(P.items()) if len(set(v))>1})
for i,r in enumerate(R):
    k=key[f'{s}{i+1}']; print('\n== reader',i+1,'numbers mean',{n+1:x for n,x in enumerate(k)}); print('JOIN',r['join'])
    for q in r['routes']: print(k[q['route']-1],'| best:',q['bestMoment'],'| worst:',q['worstMoment'],'| faults:',q['hardFaults'])
