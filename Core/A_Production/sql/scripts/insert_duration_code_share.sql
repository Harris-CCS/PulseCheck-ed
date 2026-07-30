if not exists (select site from code_share where cs_name = 'duration_override')
begin
INSERT INTO code_share (site, cs_name, cs_site)
SELECT o.site, 'duration_override', o.site
FROM org o
LEFT JOIN code_share cs ON cs.site = o.site AND cs.cs_name = 'duration_override'
WHERE cs.site IS NULL
end