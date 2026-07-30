-- Column size adjustments for PulseCheck tales

USE ibex

go

IF EXISTS (SELECT * from sysobjects WHERE id = object_id('alg') and OBJECTPROPERTY(id, 'IsUserTable') = 1)
  BEGIN
    IF (SELECT length FROM syscolumns WHERE name = 'drug' and id = object_id('alg')) < 9
      BEGIN
        alter table ibex..alg alter column drug varchar(9)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'name' and id = object_id('alg')) < 255
      BEGIN
        alter table ibex..alg alter column name varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'cmt' and id = object_id('alg')) < 255
      BEGIN
        alter table ibex..alg alter column cmt varchar(255)
      END
  END

go

IF EXISTS (SELECT * from sys.indexes i,sys.tables t WHERE i.name = 'dnumidx' and t.name='frm' and i.object_id=t.object_id)
  BEGIN
    DROP INDEX frm.dnumidx
  END

go

IF EXISTS (SELECT * from sysobjects WHERE id = object_id('frm') and OBJECTPROPERTY(id, 'IsUserTable') = 1)
  BEGIN
    IF (SELECT length FROM syscolumns WHERE name = 'dnum' and id = object_id('frm')) < 9
      BEGIN
        alter table ibex..frm alter column dnum varchar(9)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'brand' and id = object_id('frm')) < 255
      BEGIN
        alter table ibex..frm alter column brand varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'active' and id = object_id('frm')) < 255
      BEGIN
        alter table ibex..frm alter column active varchar(255)
      END

  END

go

CREATE  INDEX [dnumidx] ON [dbo].[frm]([dnum]) ON [PRIMARY]

go

IF EXISTS (SELECT * from sysobjects WHERE id = object_id('med_details') and OBJECTPROPERTY(id, 'IsUserTable') = 1)
  BEGIN
    IF (SELECT length FROM syscolumns WHERE name = 'brand_name' and id = object_id('med_details')) < 255
      BEGIN
        alter table ibex..med_details alter column brand_name varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'active_name' and id = object_id('med_details')) < 255
      BEGIN
        alter table ibex..med_details alter column active_name varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'drug_route' and id = object_id('med_details')) < 255
      BEGIN
        alter table ibex..med_details alter column drug_route varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'drug_form' and id = object_id('med_details')) < 255
      BEGIN
        alter table ibex..med_details alter column drug_form varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'drug_strength' and id = object_id('med_details')) < 255
      BEGIN
        alter table ibex..med_details alter column drug_strength varchar(255)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'drug_id' and id = object_id('med_details')) < 9
      BEGIN
        alter table ibex..med_details alter column drug_id varchar(9)
      END
    IF (SELECT length FROM syscolumns WHERE name = 'active_id' and id = object_id('med_details')) < 9
      BEGIN
        alter table ibex..med_details alter column active_id varchar(9)
      END
  END

go

IF EXISTS (SELECT * from sysobjects WHERE id = object_id('rxl') and OBJECTPROPERTY(id, 'IsUserTable') = 1)
BEGIN
  IF (SELECT length FROM syscolumns WHERE name = 'brand' and id = object_id('rxl')) < 255
    BEGIN
      alter table ibex..rxl alter column brand varchar(255)
    END
  IF (SELECT length FROM syscolumns WHERE name = 'route' and id = object_id('rxl')) < 255
    BEGIN
      alter table ibex..rxl alter column route varchar(255)
    END
  IF (SELECT length FROM syscolumns WHERE name = 'doseform' and id = object_id('rxl')) < 255
    BEGIN
      alter table ibex..rxl alter column doseform varchar(255)
    END
  IF (SELECT length FROM syscolumns WHERE name = 'strength' and id = object_id('rxl')) < 255
    BEGIN
      alter table ibex..rxl alter column strength varchar(255)
    END
END

