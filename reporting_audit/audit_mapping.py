import csv,json,re,sys
from pathlib import Path
from collections import Counter
sys.path.insert(0,str(Path('work').resolve()))
from audit_expanded_years import eligible_records
selected=list(eligible_records(2010,2020,True))
expected={};counts=Counter();prefix=Counter()
for k,(r,t,n) in enumerate(selected,1):
 era='2010–2015' if int(r[0])<2016 else ('2016–2017' if int(r[0])<2018 else '2018–2020')
 counts[era,'screened']+=1
 good=bool(re.fullmatch(r'T[1-4][a-c]?',t) and re.fullmatch(r'N[0-3][ab]?',n))
 counts[era,'included' if good else 'excluded']+=1
 if not good:continue
 if era=='2016–2017':
  prefix['T_'+r[25][0]]+=1;prefix['N_'+r[26][0]]+=1
 expected[str(k)]=[str(k),r[0],str(int(r[5].split()[0].rstrip('+'))),r[6],t[:2],n[:2],str(int(r[12])),str(int(r[14]=='Dead')),r[1],r[13]]
actual={}
for f in ['development.csv','temporal_2020.csv']:
 with Path('work/seer_model_data',f).open() as h:
  for r in csv.reader(h):
   if r[0]!='row_key':actual[r[0]]=r
assert expected==actual
out=Path('work/ijs_strengthening')
with (out/'stage_mapping_audit.csv').open('w',newline='') as h:
 w=csv.writer(h);w.writerow(['diagnosis_era','screened','included','excluded'])
 for era in ['2010–2015','2016–2017','2018–2020']:w.writerow([era,*[counts[era,k] for k in ['screened','included','excluded']]])
(out/'stage_mapping_audit.json').write_text(json.dumps({'matched_model_records':len(actual),'development_n':sum(r[1]!='2020' for r in actual.values()),'temporal_n':sum(r[1]=='2020' for r in actual.values()),'exact_record_match':True,'combined_prefix_counts':dict(prefix)},indent=2))
print((out/'stage_mapping_audit.json').read_text())
