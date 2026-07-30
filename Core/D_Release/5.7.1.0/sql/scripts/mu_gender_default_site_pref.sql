INSERT INTO site_preferences (site, field_num, field_val, field_name, field_seq)
SELECT o.site, 5, 'GE', 'gender_system', 0
FROM org o
LEFT JOIN site_preferences sp ON sp.site = o.site AND sp.field_num = 5 AND sp.field_name = 'gender_system'
WHERE sp.site IS NULL
