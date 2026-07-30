USE ibex
GO
ALTER TABLE alg ALTER COLUMN drug VARCHAR(9)
GO
ALTER TABLE alg ALTER COLUMN name VARCHAR(255)
GO
ALTER TABLE alg ALTER COLUMN cmt VARCHAR(100)
GO
DROP INDEX frm.dnumidx
GO
ALTER TABLE frm ALTER COLUMN dnum VARCHAR(9)
GO
CREATE  INDEX [dnumidx] ON [dbo].[frm]([dnum]) ON [PRIMARY]
GO
ALTER TABLE med_details ALTER COLUMN drug_id VARCHAR(9)
GO
ALTER TABLE med_details ALTER COLUMN active_id VARCHAR(9)
GO
USE fdb_data
GO
CREATE TABLE multum_ndc_codes(
    ndc_skip char(11) NOT NULL,
    ndc_code char(11) NOT NULL)
GO
CREATE UNIQUE INDEX ndcix ON multum_ndc_codes (ndc_skip,ndc_code)
GO
CREATE TABLE multum_denorm(
  ndc char(11) NOT NULL,
  brand varchar(255) NOT NULL,
  brand_full varchar(255) NOT NULL,
  long_brand varchar(255) NOT NULL,
  multum int NOT NULL,
  drug varchar(9) NOT NULL,
  route varchar(40) NOT NULL,
  dose varchar(40) NOT NULL,
  strength varchar(60) NOT NULL,
  active varchar(255) NOT NULL,
  hic_list varchar(255) NOT NULL,
  drugcat int NOT NULL,
  gti tinyint NOT NULL)
GO
CREATE UNIQUE INDEX ndcix ON multum_denorm (ndc)
GO
CREATE INDEX drugcatix ON multum_denorm (drugcat)
GO
CREATE INDEX multumix ON multum_denorm (multum)
GO
CREATE INDEX brandix ON multum_denorm (brand)
GO
CREATE TABLE multum_cat(
  cat int NOT NULL, subcat int NOT NULL, catname varchar(255) NOT NULL)
GO
CREATE UNIQUE INDEX catix ON multum_cat (cat,subcat)
GO
