INSERT INTO site_preferences (site, field_num, field_val, field_name, field_seq)
select o.site, 5, 'N', 'ectas', 0
from org o
left join site_preferences s on s.site = o.site and s.field_name = 'ectas'
where SUBSTRING(opts, 62, 1) = 'Y' AND s.site is null
