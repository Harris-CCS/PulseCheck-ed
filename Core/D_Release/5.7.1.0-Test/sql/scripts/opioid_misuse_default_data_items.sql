INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 14, 'duration_override', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 14 AND di.name = 'duration_override'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 14, 'daily_med_mme', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 14 AND di.name = 'daily_med_mme'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 14, 'cs_indication', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 14 AND di.name = 'cs_indication'
WHERE di.site IS NULL
