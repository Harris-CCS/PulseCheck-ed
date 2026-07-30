-- Sexual Orientation

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 4, 'sexual_orientation', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 4 AND di.name = 'sexual_orientation'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 11, 'sexual_orientation', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 11 AND di.name = 'sexual_orientation'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 12, 'sexual_orientation', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 12 AND di.name = 'sexual_orientation'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 6, 'sexual_orientation', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 6 AND di.name = 'sexual_orientation'
WHERE di.site IS NULL


-- Gender Identity

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 4, 'gender_identity', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 4 AND di.name = 'gender_identity'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 11, 'gender_identity', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 11 AND di.name = 'gender_identity'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 12, 'gender_identity', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 12 AND di.name = 'gender_identity'
WHERE di.site IS NULL

INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 6, 'gender_identity', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 6 AND di.name = 'gender_identity'
WHERE di.site IS NULL
