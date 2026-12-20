import csv
import re
import statistics
import sys
from pathlib import Path

sys.path.insert(0, str(Path('work').resolve()))
from audit_expanded_years import eligible_records

groups = {
    (cohort, complete): []
    for cohort in ('development', 'temporal_validation')
    for complete in (True, False)
}
for row, t, n in eligible_records(2010, 2020, exclude_cardia=True):
    t_known = bool(re.fullmatch(r'T[1-4][a-c]?', t))
    n_known = bool(re.fullmatch(r'N[0-3][ab]?', n))
    cohort = 'temporal_validation' if row[0] == '2020' else 'development'
    groups[cohort, t_known and n_known].append((row, t_known, n_known))

assert [len(group) for group in groups.values()] == [11639, 570, 942, 29]
with Path('work/formal/complete_case_audit.csv').open('w', newline='') as dest:
    writer = csv.writer(dest)
    writer.writerow(['cohort', 'tn_complete', 'n', 'age_median', 'female',
                     't_unmapped_only', 'n_unmapped_only', 'both_unmapped',
                     'death_by_day_1095', 'censor_before_day_1095', 'known_event_free_day_1095'])
    for (cohort, complete), group in groups.items():
        events = sum(row[14] == 'Dead' and int(row[12]) <= 1095 for row, _, _ in group)
        censored = sum(row[14] == 'Alive' and int(row[12]) < 1095 for row, _, _ in group)
        writer.writerow([cohort, complete, len(group),
                         statistics.median(int(row[5].split()[0].rstrip('+')) for row, _, _ in group),
                         sum(row[6] == 'Female' for row, _, _ in group),
                         sum(not t and n for _, t, n in group),
                         sum(t and not n for _, t, n in group),
                         sum(not t and not n for _, t, n in group),
                         events, censored, len(group) - events - censored])
