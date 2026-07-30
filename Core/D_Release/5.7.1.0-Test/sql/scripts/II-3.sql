IF EXISTS (SELECT NULL)
BEGIN
-- set 'iv_edit' state for historical entries
update med set iv_edit=NULL where give_usr=0
update med set iv_edit='G' where give_usr>0
update med set iv_edit='S' where stop_usr>0
update med set iv_edit='C' where cpt_losecslink>0

-- create the 'ibex..data_items' entries for 'i_and_i'
INSERT INTO data_items (site, type, name, value, modified_user, modified_date)
SELECT o.site, 6, 'i_and_i', 'A', 0, CURRENT_TIMESTAMP
FROM org o
LEFT JOIN data_items di ON di.site = o.site AND di.type = 6 AND di.name = 'i_and_i'
WHERE di.site IS NULL
END
