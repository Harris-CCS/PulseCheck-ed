IF NOT EXISTS (SELECT site FROM code_share WHERE cs_name = 'gender_identity')
BEGIN
INSERT INTO code_share (site, cs_name, cs_site)
SELECT o.site, 'gender_identity', o.site
FROM org o
LEFT JOIN code_share cs ON cs.site = o.site AND cs.cs_name = 'gender_identity'
WHERE cs.site IS NULL
END

IF NOT EXISTS (SELECT site FROM code_share WHERE cs_name = 'sexual_orientation')
BEGIN
INSERT INTO code_share (site, cs_name, cs_site)
SELECT o.site, 'sexual_orientation', o.site
FROM org o
LEFT JOIN code_share cs ON cs.site = o.site AND cs.cs_name = 'sexual_orientation'
WHERE cs.site IS NULL
END