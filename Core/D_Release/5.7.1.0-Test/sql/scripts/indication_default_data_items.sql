INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 10, 'indication', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 10 AND di.name = 'indication'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 14, 'indication', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 14 AND di.name = 'indication'
WHERE di.site IS NULL
