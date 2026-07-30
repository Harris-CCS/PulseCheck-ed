IF NOT EXISTS(select * FROM information_schema.columns WHERE table_name = 'bcm' AND column_name = 'combo')
	ALTER TABLE bcm ADD combo VARCHAR(20)
else
	ALTER TABLE bcm alter column combo VARCHAR(20)

IF NOT EXISTS(select * FROM information_schema.columns WHERE table_name = 'bcm' AND column_name = 'ndc')
	ALTER TABLE bcm ADD ndc VARCHAR(20)
else
	ALTER TABLE bcm ALTER COLUMN ndc VARCHAR(20)

ALTER TABLE bcm ALTER column drug VARCHAR(10)
UPDATE bcm SET drug=RTRIM(drug)

UPDATE bcm SET barcode=RTRIM(barcode)