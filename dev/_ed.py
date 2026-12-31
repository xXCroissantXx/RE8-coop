import os
def edit(p, reps, append=()):
    s=open(p,encoding='utf-8',newline='').read(); crlf='\r\n' in s
    for r in reps:
        a,b=r[0],r[1]; n=r[2] if len(r)>2 else 1
        if crlf: a,b=a.replace("\n","\r\n"),b.replace("\n","\r\n")
        assert s.count(a)==n,(p,s.count(a),a[:90]); s=s.replace(a,b)
    open(p+'.tmp','w',encoding='utf-8',newline='').write(s); os.replace(p+'.tmp',p)
