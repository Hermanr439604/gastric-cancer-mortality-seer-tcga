"""Render vector figures from nonidentifying summaries. Python 3, ReportLab, Pillow and pypdfium2."""
import csv,os,math,sys,json,statistics as st
from pathlib import Path as P
from xml.sax.saxutils import escape
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics as pm
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor
from collections import Counter
import pypdfium2 as pdf
from PIL import Image
Image.MAX_IMAGE_PIXELS=150000000
font=P(os.getenv('FIG_FONTS','/System/Library/Fonts/Supplemental'))
for ft,f in [('R','Arial.ttf'),('B','Arial Bold.ttf')]:pm.registerFont(TTFont(ft,str(font/f)))
K='#142942';S='#465e71';G='#d8e2ea';M='#8da4b6';N='#304d78';U='#0067ac';V='#6943af';T='#007e74';O='#bd4d19';D='#95550e';W='#ffffff';Z='#eff4f7';PBL='#edf6fc';PG='#e0f3ef';PP='#eee8f8';PO='#fdefe5'
w=520;scale=174/25.4*72/w
def mix(a,b,z):
 return '#'+''.join('%02x'%round(int(a[i:i+2],16)*(1-z)+int(b[i:i+2],16)*z) for i in [1,3,5])
def read(n):return list(csv.DictReader(open(root/'data'/(n+'.csv'),encoding='utf-8-sig')))
def val(r,keys):return [float(r[k]) for k in keys.split()]
def sub(d,**kw):return [r for r in d if all(r[k]==str(v) for k,v in kw.items())]
def fmt(x,d=2,plus=False):return (('+' if plus and x>0 else '')+f'{x:.{d}f}').replace('-','−')
def ci(v,d=2,plus=False):return fmt(v[0],d,plus)+' ('+fmt(v[1],d)+' to '+fmt(v[2],d)+')'
def lin(a,b,l,r):return lambda v:l+(r-l)*(v-a)/(b-a)
def start(name,height):
 global c,h,svg,base,boxes
 h=height;base=root/name;boxes=[]
 c=canvas.Canvas(str(base)+'.pdf',pagesize=(w*scale,h*scale),invariant=1);c.setCreator('Scientific graphics');c.setAuthor('');c.setTitle(name);c.scale(scale,scale);c.setLineCap(0);c.setLineJoin(1)
 svg=[f'<svg xmlns="http://www.w3.org/2000/svg" width="174mm" height="{174*h/w:.3f}mm" viewBox="0 0 520 {h}" font-family="Arial, sans-serif" stroke-linejoin="round">']
 box(0,0,w,h,W)
def box(x,y,b,a,col):
 c.setFillColor(HexColor(col));c.rect(x,h-y-a,b,a,fill=1,stroke=0)
 svg.append(f'<rect x="{x:.3f}" y="{y:.3f}" width="{b:.3f}" height="{a:.3f}" fill="{col}"/>')
def line(x,y,X,Y,col=G,l=.62,dash=()):
 path([(x,y),(X,Y)],col,l,dash)
def path(points,col=K,l=1,dash=(),fill=None):
 if len(points)<2:return
 p=c.beginPath();s=''
 for j,(x,y) in enumerate(points):
  (p.lineTo if j else p.moveTo)(x,h-y);s+=('L' if j else 'M')+f'{x:.3f} {y:.3f} '
 if fill:p.close();s+='Z';c.setFillColor(HexColor(fill))
 if col:c.setStrokeColor(HexColor(col))
 c.setLineWidth(l);c.setDash(list(dash));c.drawPath(p,stroke=int(bool(col)),fill=int(bool(fill)));c.setDash([])
 da=' stroke-dasharray="'+' '.join(map(str,dash))+'"' if dash else ''
 svg.append(f'<path d="{s}" fill="{fill or "none"}" stroke="{col or "none"}" stroke-width="{l}"{da}/>')
def ribbon(x,y,X,Y,a,col):
 coords=[(x+(X-x)*v/80,y+(Y-y)*(v/80)**2*(3-2*v/80)) for v in range(81)]
 path(coords+[(i,j+a) for i,j in reversed(coords)],None,fill=col)
def mark(x,y,col=K,r=3,style='o',white=False):
 f=W if white else col
 if style=='o':
  c.setStrokeColor(HexColor(col));c.setFillColor(HexColor(f));c.setLineWidth(.95);c.circle(x,h-y,r,stroke=1,fill=1)
  svg.append(f'<circle cx="{x:.3f}" cy="{y:.3f}" r="{r}" stroke="{col}" stroke-width=".95" fill="{f}"/>')
 else:
  a={'s':[(-1,-1),(1,-1),(1,1),(-1,1)],'d':[(0,-1.28),(1.28,0),(0,1.28),(-1.28,0)],'t':[(0,-1.25),(1.23,1),(-1.23,1)]}[style]
  path([(x+r*i,y+r*j) for i,j in a],col,.9,fill=f)
def tx(x,y,s,sz=8.3,col=K,b=False,align='l',rot=False):
 s=str(s);ft='B' if b else 'R';a={'l':0,'m':.5,'r':1}[align];dx=pm.stringWidth(s,ft,sz)
 c.saveState();c.translate(x,h-y);c.rotate(90 if rot else 0);c.setFont(ft,sz);c.setFillColor(HexColor(col));c.drawString(-a*dx,0,s);c.restoreState()
 ax=['start','middle','end'][int(2*a)];tr=f' transform="rotate(-90 {x} {y})"' if rot else ''
 svg.append(f'<text x="{x}" y="{y}" fill="{col}" font-size="{sz}" font-weight="{700 if b else 400}" text-anchor="{ax}"{tr}>{escape(s)}</text>')
 if not rot:
  L=x-a*dx;R=L+dx
  if L<0 or R>520 or y>h:print('outside',base,s,L,R,y)
  for i,j,Y,t,z in boxes:
   if min(j,R)-max(i,L)>.9 and abs(Y-y)<.80*min(sz,z):print('collision',base,t,s,round(y))
  boxes.append((L,R,y,s,sz))
def mid(x,y,s,*a):tx(x,y,s,*a,align='m')
def rt(x,y,s,*a):tx(x,y,s,*a,align='r')
def head(x,y,tag,title):
 tx(x,y,tag,10.7,K,1);tx(x+14,y,title,9.7,K,1)
def dotleg(x,y,col,title,shape='o',empty=False):
 mark(x,y-2.7,col,2.6,shape,empty);tx(x+7,y,title,8.1,K,1)
def err(X,y,v,col=T,shape='o',r=2.65,empty=False):
 m,l,u=map(X,v);line(l,y,u,y,col,1.15)
 for a in [l,u]:line(a,y-3.1,a,y+3.1,col,.95)
 mark(m,y,col,r,shape,empty)
def axis(X,y1,y2,ticks,zero=True,post='',sz=8):
 for i in ticks:
  isz=zero and i==0
  line(X(i),y1,X(i),y2,S if isz else G,.7 if isz else .46,(2.4,2) if isz else ())
  mid(X(i),y2+11,str(i).replace('-','−')+post,sz,S)
 line(X(ticks[0]),y2,X(ticks[-1]),y2,M,.7)
def grid(X,Y,xs,ys,xlabel='',ylabel='',suffix='',sy='',off=28):
 for i in ys:
  line(X(xs[0]),Y(i),X(xs[-1]),Y(i),G if i!=ys[0] else M,.55)
  rt(X(xs[0])-5,Y(i)+2.7,str(i).replace('-','−')+sy,8,S)
 for j in xs:
  line(X(j),Y(ys[0]),X(j),Y(ys[-1]),G if j!=xs[0] else M,.5)
  mid(X(j),Y(ys[0])+11,str(j)+suffix,8,S)
 if xlabel:mid((X(xs[0])+X(xs[-1]))/2,Y(ys[0])+24,xlabel,8.3,K,1)
 if ylabel:tx(X(xs[0])-off,(Y(ys[0])+Y(ys[-1]))/2,ylabel,8.3,K,1,'m',True)
def band(data,x,y,X,Y,col,lo='lower',hi='upper',steps=False,pattern=(),tint=.19,width=1.5):
 def trace(key):
  pts=[]
  for row in data:
   i=X(float(row[x]));j=Y(float(row[key]))
   if steps and pts:
    if j==pts[-1][1]:continue
    pts.append((i,pts[-1][1]))
   pts.append((i,j))
  if steps:pts.append((X(float(data[-1][x])),pts[-1][1]))
  return pts
 if lo:path(trace(lo)+trace(hi)[::-1],None,fill=mix(W,col,tint))
 if y:path(trace(y),col,width,pattern)
def end():
 c.showPage();c.save();P(str(base)+'.svg').write_text('\n'.join(svg+['</svg>']))
 doc=pdf.PdfDocument(str(base)+'.pdf');a=doc[0].render(scale=2.1).to_pil().convert('RGB');a.save(str(base)+'.jpg',quality=94,subsampling=0)
def rule(y):line(7,y,513,y,G,.8)
def a1():
 start('Fig1',390)
 data=read('annual');tot=lambda rows,k:sum(int(r[k])for r in rows)
 cohorts=[data[:10],data[10:11],data[11:]];ns=[tot(i,'n')for i in cohorts];assert ns==[12209,971,1979]
 head(8,15,'a','Selection of gastric adenocarcinoma cohorts in SEER')
 rt(512,15,'Band width represents patients',8,S)
 tx(10,39,'Screened, 2010–2022',8.6,K,1);tx(10,52,'15,159',11.8,K,1)
 mid(203,31,'Development, 2010–2019',8.6,K,1);mid(203,43,'12,209',10,K,1)
 k=100/sum(ns)
 ribbon(14,59,203,48,12209*k,'#bbdaec')
 ribbon(14,59+12209*k,203,145,971*k,'#b6a0de')
 ribbon(14,59+13180*k,203,172,1979*k,'#d6e2e8')
 box(10,59,4,100,N)
 for y,n,col in [(48,12209,U),(145,971,V),(172,1979,M)]:box(201,y,4,k*n,col)
 ribbon(205,48,377,28,11639*k,'#6eb3d6')
 ribbon(205,48+k*11639,377,119,570*k,'#ccd9e2')
 ribbon(205,145,377,143,942*k,'#9069c8')
 ribbon(205,145+942*k,377,165,29*k,'#9dafbd')
 for y,n,col in [(28,11639,U),(119,570,M),(143,942,V),(165,29,M)]:box(376,y,4,k*n,col)
 tx(386,54,'Development',8.8,U,1);tx(386,70,'11,639',12,U,1);tx(386,81,'Mappable T and N',8,S)
 tx(386,124,'570   Unresolved T or N',8.2,S,1)
 tx(386,149,'942   Temporal validation',8.7,V,1);tx(386,168,'29   Unresolved T or N',8.1,S,1)
 mid(201,140,'2020   ·   971',8.2,V,1)
 tx(212,178,'1,979   Follow-up audit, 2021–2022',8.7,K,1)
 tx(212,189,'Descriptive only',8.1,S)
 rule(198);line(304,205,304,381)
 head(8,214,'b','Screened patients by diagnosis year')
 for x,l,r,t in [(0,0,6,'AJCC 7 derived'),(1,6,8,'Combined'),(2,8,13,'EOD 2018')]:
  left=39+l*19.65;right=39+r*19.65;line(left+1,236,right-1,236,[U,N,V][x],1.6);mid((left+right)/2,231,t,7.9,S,1)
 Y=lin(0,1500,354,244)
 for v in [0,500,1000,1500]:
  line(39,Y(v),295,Y(v),G);rt(35,Y(v)+2.5,f'{v:,}',7.8,S)
 for i,r in enumerate(data):
  v=int(r['n']);x=39+(i+.5)*19.65
  box(x-7.1,Y(v),14.2,354-Y(v),U if i<10 else V if i==10 else M)
  if i%2==0:mid(x,366,r['year'],7.9,S)
 for i in (6,8):line(39+i*19.65,241,39+i*19.65,354,M,.6,(2,2))
 tx(12,299,'Patients',8.1,K,1,'m',True);mid(167,381,'Year of diagnosis',8.2,K,1)
 head(312,214,'c','Status at three years')
 for i,(s,cl) in enumerate([('Died',O),('Alive',T),('Censored',M)]):
  x=[313,368,422][i];box(x,225,7,7,cl);tx(x+10,232,s,8,S)
 for i,(d,label) in enumerate(zip(cohorts,['2010–19','2020','2021–22'])):
  y=241+i*18;tx(313,y+9,label,8,K,1);x=355
  for k,col in zip(['dead','alive','censored'],[O,T,'#cbd8e2']):
   v=tot(d,k)/ns[i];dx=v*156;box(x,y,dx,13,col)
   if dx>25:mid(x+dx/2,y+9.6,f'{v:.1%}',7.9,K if k=='censored' else W,1)
   x+=dx
 line(312,299,512,299);head(312,315,'d','Unresolved stage (%)')
 dotleg(453,315,U,'T');dotleg(488,315,V,'N','t')
 X=lin(0,8,373,508);axis(X,322,367,[0,2,4,6,8],False)
 for i,(d,label) in enumerate(zip([data[:6],data[6:8],data[8:11]],['2010–15','2016–17','2018–20'])):
  y=330+14*i;tx(313,y+2.8,label,8,K,1)
  for j,z in enumerate(['T','N']):mark(X(tot(d,z)/tot(d,'n')*100),y-2.6+5.2*j,[U,V][j],2.25,['o','t'][j])
 end()
def a2():
 start('Fig2',452)
 head(8,15,'a','Fivefold prediction groups');head(278,15,'b','Paired differences in Brier score')
 line(269,6,269,173);r=read('ranking_development');cc=Counter(x['prediction_group'] for x in r);assert len(cc)==52
 tx(9,30,'Top 10 of 52 groups',8,S);mid(159,30,'Δ vs best',8,S,1);rt(261,30,'Score',8,S,1)
 X=lin(0,.0015,119,221);axis(X,37,157,[0,.0005,.001,.0015],True,sz=7.6)
 for i,g in enumerate(list(cc)[:10]):
  z=sub(r,prediction_group=g)[0];s=z['configuration'].replace('StepCox[backward]','StepCox (B)').replace('StepCox[both]','StepCox (2)')
  v=float(z['five_fold_brier']);y=43+i*11.9
  tx(9,y+2.6,s+(f' ×{cc[g]}' if cc[g]>1 else ''),7.7,T if not i else K,not i)
  line(X(0),y,X(v-float(r[0]['five_fold_brier'])),y,'#93b6ca',1.35);mark(X(v-float(r[0]['five_fold_brier'])),y,T if not i else N,2.35,'d' if not i else 'o')
  rt(261,y+2.6,fmt(v,5),7.9,T if not i else S,not i)
 tx(278,30,'2020 validation  ·  942 patients',8.1,S)
 X=lin(-.005,.01,287,502);axis(X,38,139,[-.005,0,.005,.01])
 vals=read('temporal_performance')
 for i,(name,key,col) in enumerate([('GBM − Cox','Brier_ML_minus_Cox',T),('Cox − T/N Cox','Brier_Cox_minus_TN_Cox',N)]):
  y=54+i*50;v=val(sub(vals,metric=key)[0],'estimate lower upper')
  box(278,y-9,233,13,W);tx(278,y,name,8.2,K,1);rt(511,y,ci(v,4,True),8.05,col,1)
  err(X,y+17,v,col,'d' if i==0 else 'o',3.2)
 mid(395,166,'Negative differences favour the first model',8,S,1)
 rule(179);head(8,195,'c','Three-year calibration and predicted risk');rt(512,195,'Pointwise 95% CI',8.1,S)
 data=read('temporal_calibration');density=read('density')
 for i,(model,c1,label) in enumerate([('Cox',N,'Four-variable Cox'),('ML',T,'Gradient boosting')]):
  x=54+i*258;X=lin(0,100,x,x+156);Y=lin(0,100,370,214)
  tx(x,209,label,8.8,c1,1)
  rt(x+156,209,'AUC  '+fmt(float(sub(vals,metric='AUC_'+model)[0]['estimate']),3),8.2,c1,1)
  grid(X,Y,[0,25,50,75,100],[0,25,50,75,100],ylabel='Observed mortality (%)' if not i else '',off=29)
  t=sub(data,model=model);band(t,'predicted','observed',lambda v:X(100*v),lambda v:Y(100*v),c1,tint=.2)
  line(x,370,x+156,214,K,.9,(3,2))
  tx(x+7,228,'Ideal',7.9,S,1);line(x+27,225,x+44,225,K,.9,(3,2))
  y=lin(0,2.5,423,389)
  pts=[(X(float(row['x'])*100),y(float(row['y']))) for row in sub(density,key=model)]
  path([(x,423)]+pts+[(x+156,423)],None,fill=mix(W,c1,.25));path(pts,c1,1.1)
  line(x,423,x+156,423,M)
  for j in [0,2]:rt(x-4,y(j)+2.6,j,7.8,S)
  if i==0:tx(15,407,'Density',8.1,K,1,'m',True)
  mid(x+78,440,'Predicted mortality (%)',8.3,K,1)
 line(263,202,263,444)
 end()
def a3():
 start('Fig3',404)
 head(8,16,'a','Mean absolute SHAP');head(199,16,'b','Distribution of signed SHAP values')
 line(190,6,190,194)
 imp=read('shap_importance');q=read('shap_summary_quantiles');s=read('contributions')
 X=lin(-25,35,210,498);x=lin(0,10,65,155)
 axis(x,29,166,[0,5,10],False);axis(X,29,166,[-25,-15,-5,0,5,15,25,35])
 for i,(name,label,col) in enumerate(zip(['age','T','N','sex'],['Age','T category','N category','Sex'],[V,T,U,D])):
  y=46+i*34;v=100*float(sub(imp,variable=name)[0]['mean_abs']);tx(8,y+3,label,8.55,K,1)
  box(x(0),y-6,x(v)-x(0),12,col);tx(x(v)+4,y+2.9,fmt(v),8.1,col,1)
  a=sub(s,key=name);peak=max(float(b['y']) for b in a);p=[(X(float(t['x'])),14*float(t['y'])/peak) for t in a]
  idx=[i for i,(_,d) in enumerate(p) if d>.09];p=p[max(0,min(idx)-1):max(idx)+2]
  path([(xx,y-k) for xx,k in p]+[(xx,y+k) for xx,k in p[::-1]],col,.57,fill=mix(W,col,.28))
  f=val(sub(q,variable=label)[0],'p05 p25 p50 p75 p95')
  line(X(f[0]),y,X(f[4]),y,col,1.12);line(X(f[1]),y,X(f[3]),y,col,4)
  mark(X(f[2]),y,col,2.65,'o',True)
 for xx in [110,355]:mid(xx,191,'Contribution (percentage points)',8.1,K,1)
 rule(202);head(8,218,'c','Age-specific calibration in 2020');rt(511,218,'Predicted minus observed mortality',8.2,S)
 data=read('age');X=lin(-10,20,238,402)
 tx(9,236,'Age (n)',8,S,1);tx(90,236,'Model',8,S,1);rt(180,236,'KM',8,S,1);rt(224,236,'Predicted',8,S,1)
 mid(320,236,'Error (pp)',8,S,1);rt(510,236,'Error (95% CI)',8,S,1)
 box(7,332,506,44,PP);axis(X,242,378,[-10,0,10,20])
 for i,(gr,lab) in enumerate([('<65','<65'),('65-74','65–74'),('75+','≥75')]):
  y=251+i*45
  for j,(m,col,label,style) in enumerate(zip(['TN_Cox','Cox','ML'],[D,N,T],['T/N Cox','Cox','GBM'],['t','s','o'])):
   a=sub(data,period='Temporal',gr=gr,model=m)[0];Y=y+j*13
   if j==1:
    tx(9,Y+3,lab+'  ('+a['N']+')',8.6,K,1);rt(180,Y+3,f'{float(a["km"]):.1%}',8.4,K,1)
   tx(90,Y+3,label,8.1,col,1);rt(224,Y+3,f'{float(a["mean"]):.1%}',8.25,col,1)
   v=[100*z for z in val(a,'delta low high')];err(X,Y,v,col,style,2.4);rt(510,Y+3,ci(v,1,True),8.2,col,i==2)
  if i<2:line(8,y+35,511,y+35)
 tx(9,399,'KM, Kaplan–Meier estimate. Positive errors indicate overprediction. All ages refer to diagnosis.',8,S)
 end()
def as1():
 start('FigS1',406)
 head(8,16,'a','Development cohort');rt(512,16,'SEER 2010–2019   ·   11,639 patients',8.6,N,1)
 tx(9,35,'1,095-day status',8.3,K,1)
 x=106
 for n,col in [(4730,N),(6678,T),(231,M)]:
  width=n/11639*404;box(x,24,width,16,col)
  if n>400:mid(x+width/2,35.5,('Died   ' if n==4730 else 'Alive   ')+f'{n:,}',8.6,W,1)
  x+=width
 rt(511,53,'231 censored before day 1,095',8.1,S);rule(62)
 head(8,78,'b','Nested cross-validation');dotleg(312,78,U,'Training');dotleg(386,78,V,'Held out','s')
 d=read('cv_partition_audit')
 tx(9,97,'Outer fold',8.2,S,1);mid(177,97,'Development partitions',8.25,K,1);rt(354,97,'Training n',8,S,1);rt(431,97,'Held-out n',8,S,1);rt(510,97,'Deaths¹',8,S,1)
 for i,r in enumerate(d):
  y=112+i*17;mid(29,y+3,i+1,8.4,K,1)
  for j,row in enumerate(d):
   x=63+sum(int(q['held_n']) for q in d[:j])/11639*229
   box(x,y-6,int(row['held_n'])/11639*229-1.4,12,V if i==j else '#bfdeef')
   if i==j:mid(x+22,y+2.8,'Test',8,W,1)
  for j,k in enumerate(['training_n','held_n','held_deaths_by_1095']):rt([354,431,510][j],y+3,f'{int(r[k]):,}',8.45,[U,V,K][j],1)
 tx(9,201,'Five inner folds per training set selected among 101 configurations. Each patient was held out once.',8.5,K)
 tx(9,215,'¹ Deaths by day 1,095 in the held-out fold. Only training data informed fitting and score conversion.',8,S)
 rule(226);head(8,242,'c','Final selection and model lock')
 for i,(title,txt,col) in enumerate([('Fivefold predictions','Development data only',N),('Lowest mean Brier score','Gradient boosting selected',U),('Refit and lock','All 11,639 patients',T)]):
  x=[10,196,385][i];tx(x,262,title,9.2,col,1);tx(x,277,txt,8.5,S)
  if i<2:
   xx=x+133;line(xx,263,xx+40,263,S,1);path([(xx+35,260),(xx+40,263),(xx+35,266)],S,1)
 rule(291);head(8,308,'d','Evaluation with fixed predictions');rt(510,308,'No recalibration',8.7,S,1)
 for i,(name,n,nums,col) in enumerate([('SEER 2020   ·   Primary',942,[347,558,37],U),('TCGA-STAD   ·   Exploratory',107,[38,9,60],V)]):
  x=9+259*i;tx(x,328,name,8.8,col,1);rt(x+241,328,f'n = {n}',8.6,K,1)
  l=x
  for val1,cl in zip(nums,[N,T,M]):
   w0=241*val1/n;box(l,335,w0,14,cl);l+=w0
  for j,(v,lab) in enumerate(zip(nums,['Died','Alive','Censored'])):
   tx(x+j*76,364,lab,8.2,S);tx(x+j*76,377,v,9,K,1)
 line(259,320,259,378);tx(9,397,'Status is classified at day 1,095. In TCGA, 10 patients were at risk immediately before that day and one died on it.',8,S)
 end()
def as2():
 start('FigS2',271)
 head(8,15,'a','Within-patient prediction gaps');head(278,15,'b','Molecular subtypes within T/N')
 tx(9,30,'SEER 2020  ·  942 patients',8.2,S);tx(279,30,'TCGA-STAD  ·  107 tumours',8.2,S)
 line(267,6,267,262)
 X=lin(0,100,42,245);Y=lin(0,40,191,49)
 grid(X,Y,[0,25,50,75,100],[0,10,20,30,40],ylabel='Absolute gap (pp)',off=25,xlabel='Percentile of absolute difference')
 d=read('quantiles')
 for i,(col,key,label) in enumerate([(V,'Cox_TN','Cox vs T/N Cox'),(T,'GBM_Cox','GBM vs Cox')]):
  a=[(X(int(r['percentile'])),Y(float(r[key]))) for r in d];path(a,col,1.75,(4,2) if i else ())
  y=63+i*15;line(52,y,67,y,col,1.7,(4,2) if i else ());tx(73,y+3,label,8.5,col,1)
  for j in (50,90):mark(*a[j],col,2.6,'s' if i else 'o');rt(a[j][0]-4,a[j][1]-6,fmt(float(d[j][key])),7.9,col,1)
 tx(9,237,'Gap ≥5 pp',8.3,K,1)
 for i,(s,col) in enumerate([('Cox vs T/N Cox',V),('GBM vs Cox',T)]):
  x=86+i*91;tx(x,236,s,8.1,col,1);tx(x,253,['68.5%','8.6%'][i],11,col,1)
 gg=read('staging')
 for j,s in enumerate(['CIN','EBV','GS','MSI']):mid(344+46*j,47,s,8.15,K,1)
 for i,q in enumerate(gg):
  y=51+i*15;rt(315,y+10,q['staging'],8.05,K,1)
  for j,s in enumerate(['CIN','EBV','GS','MSI']):
   x=321+46*j;v=int(q[s]);col=mix('#e9f5f4','#005a64',v/9) if v else Z
   box(x,y,45,14,col);mid(x+22,y+10,str(v),8.15,W if v>=6 else K,v>0)
 tx(280,246,'Different subtypes in 418 of 601 pairs',8.35,T,1);tx(280,259,'Pairs share T and N categories and may reuse cases.',8,S)
 end()
def as3():
 start('FigS3',241)
 d=read('age')
 for j,period in enumerate(['OOF','Temporal']):
  x=8+j*258;head(x,15,'ab'[j],['Development   ·   Held-out folds','Temporal validation   ·   2020'][j])
  tx(x,34,'Age / model',8.1,S,1);rt(x+245,34,'Error (95% CI)',8.1,S,1)
  X=lin(-15,20,x+54,x+157)
  for i,gr in enumerate(['<65','65-74','75+']):
   y=40+i*52;box(x,y,245,13,[PBL,Z,PP][i])
  axis(X,52,196,[-15,-10,0,10,20])
  for i,gr in enumerate(['<65','65-74','75+']):
   y=40+i*52;box(x,y,245,13,[PBL,Z,PP][i])
   for k,(name,lab,col,shape) in enumerate([('TN_Cox','T/N Cox',D,'t'),('Cox','Cox',N,'s'),('ML','GBM',T,'o')]):
    r=sub(d,period=period,gr=gr,model=name)[0];v=[100*b for b in val(r,'delta low high')]
    if k==0:tx(x+2,y+9.8,['<65','65–74','≥75'][i]+f" years     n = {int(r['N']):,}",8.2,K,1)
    Y=y+20+k*12;tx(x+1,Y+3,lab,8,col,1);err(X,Y,v,col,shape,2.1);rt(x+245,Y+3,ci(v,1,True),7.9,col,False)
 line(260,6,260,209);mid(260,224,'Predicted minus observed three-year mortality (percentage points)',8.65,K,1)
 mid(260,237,'Negative values indicate underprediction. Positive values indicate overprediction.',8,S)
 end()
if __name__=='__main__':
 root=P('A')
 for f in [a1,a2,a3,as1,as2,as3]:f()
