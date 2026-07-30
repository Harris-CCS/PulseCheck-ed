update drs 
set password = case when substring(org.opts,252,1) = 'Y' then 'A_TN2br6xSPmkA_3AaTC9SSIWU' else 'A_g0gjDYaAe9.A_Q6ovNSJRuCs' end, 
last = 'Support', first = 'PulseCheck', loginid = 'PulseCheck'
from drs 
left join org on drs.site = org.site
where loginid = 'picis'