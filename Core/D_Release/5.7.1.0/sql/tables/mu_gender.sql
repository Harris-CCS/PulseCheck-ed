IF (NOT EXISTS(SELECT * FROM ibex.information_schema.columns WHERE table_name = 'pat' AND column_name = 'gender' AND data_type = 'varchar' AND character_maximum_length=10)) BEGIN
   IF EXISTS (SELECT name FROM sysindexes WHERE name='IX_pat__IbexSiteGenderLnameFnameAcctnumDob__Cmt123Cmtclass123') BEGIN
      DROP INDEX [IX_pat__IbexSiteGenderLnameFnameAcctnumDob__Cmt123Cmtclass123] ON [dbo].[pat]
   END
   IF EXISTS (SELECT name FROM sysindexes WHERE name='IX_pat_LnameFnameDobGenderSite__Ibex') BEGIN
      DROP INDEX [IX_pat_LnameFnameDobGenderSite__Ibex] ON [dbo].[pat]
   END
   IF EXISTS (SELECT name FROM sysindexes WHERE name='IX_pat_Site_patientInfo') BEGIN
      DROP INDEX [IX_pat_Site_patientInfo] ON [dbo].[pat]
   END
   ALTER TABLE ibex..pat ALTER COLUMN gender VARCHAR(10) NOT NULL;
   CREATE UNIQUE NONCLUSTERED INDEX [IX_pat__IbexSiteGenderLnameFnameAcctnumDob__Cmt123Cmtclass123] ON [dbo].[pat]
   (
	[ibex] ASC,
	[site] ASC,
	[gender] ASC,
	[lname] ASC,
	[fname] ASC,
	[acctnum] ASC,
	[dob] ASC
   )
   INCLUDE ( 	[cmt1],
	[cmt2],
	[cmt3],
	[cmt_class_1],
	[cmt_class_2],
	[cmt_class_3]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
   CREATE NONCLUSTERED INDEX [IX_pat_LnameFnameDobGenderSite__Ibex] ON [dbo].[pat]
   (
	[lname] ASC,
	[fname] ASC,
	[dob] ASC,
	[gender] ASC,
	[site] ASC
   )
   INCLUDE ( 	[ibex]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
   CREATE NONCLUSTERED INDEX [IX_pat_Site_patientInfo] ON [dbo].[pat]
   (
	[site] ASC
   )
   INCLUDE ( 	[ibex],
	[lname],
	[fname],
	[mname],
	[suffix],
	[gender],
	[age],
	[ageunits],
	[complaint],
	[dept],
	[ward],
	[bed]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END

IF (NOT EXISTS(SELECT * FROM ibex.information_schema.columns WHERE table_name = 'pat' AND column_name = 'gender_system')) BEGIN
   ALTER TABLE ibex..pat ADD gender_system VARCHAR(5);
END
ELSE BEGIN
   ALTER TABLE ibex..pat ALTER COLUMN gender_system VARCHAR(5);
END

IF (NOT EXISTS(SELECT * FROM ibex.information_schema.columns WHERE table_name = 'hst' AND column_name = 'gender' AND data_type = 'varchar' AND character_maximum_length=10)) BEGIN
   IF EXISTS (SELECT name FROM sysindexes WHERE name='hstrep08_dt') BEGIN
      DROP INDEX [hstrep08_dt] ON [dbo].[hst]
   END
   IF EXISTS (SELECT name FROM sysindexes WHERE name='IX_hst_SiteIbex__DiagnosisComplaintGenderAgeAgeunits') BEGIN
      DROP INDEX [IX_hst_SiteIbex__DiagnosisComplaintGenderAgeAgeunits] ON [dbo].[hst]
   END 
   IF EXISTS (SELECT name FROM sysindexes WHERE name='UIX_hst_SiteIbex__DiagnosisComplaintGenderAgeAgeunits') BEGIN
      DROP INDEX [UIX_hst_SiteIbex__DiagnosisComplaintGenderAgeAgeunits] ON [dbo].[hst]
   END      
   ALTER TABLE ibex..hst ALTER COLUMN gender VARCHAR(10) NOT NULL;
   CREATE NONCLUSTERED INDEX [hstrep08_dt] ON [dbo].[hst]
   (
	[site] ASC,
	[ibex_dt] ASC,
	[doctor] ASC,
	[resident] ASC,
	[drextender] ASC,
	[lname] ASC,
	[fname] ASC,
	[mname] ASC,
	[suffix] ASC
   )
   INCLUDE ( 	[age],
	[ageunits],
	[gender],
	[complaint],
	[primarynurse],
	[phone],
	[diagnosis],
	[gtime],
	[losmins],
	[extender],
	[cms],
	[firstdoctor]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
   CREATE NONCLUSTERED INDEX [IX_hst_SiteIbex__DiagnosisComplaintGenderAgeAgeunits] ON [dbo].[hst]
   (
	[site] ASC,
	[ibex] ASC
   )
   INCLUDE ( 	[age],
	[ageunits],
	[gender],
	[complaint],
	[diagnosis]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
   CREATE UNIQUE NONCLUSTERED INDEX [UIX_hst_SiteIbex__DiagnosisComplaintGenderAgeAgeunits] ON [dbo].[hst]
   (
	[site] ASC,
	[ibex] ASC
   )
   INCLUDE ( 	[age],
	[ageunits],
	[gender],
	[complaint],
	[diagnosis]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END

IF (NOT EXISTS(SELECT * FROM ibex.information_schema.columns WHERE table_name = 'hst' AND column_name = 'gender_system')) BEGIN
   ALTER TABLE ibex..hst ADD gender_system VARCHAR(5);
END
ELSE BEGIN
   ALTER TABLE ibex..hst ALTER COLUMN gender_system VARCHAR(5);
END

IF (NOT EXISTS(SELECT * FROM ibex.information_schema.columns WHERE table_name = 'adt' AND column_name = 'gender' AND data_type = 'varchar' AND character_maximum_length=10)) BEGIN
   IF EXISTS (SELECT name FROM sysindexes WHERE name='IX_adt_LastFirstDobGenderSite') BEGIN
      DROP INDEX [IX_adt_LastFirstDobGenderSite] ON [dbo].[adt]
   END
   ALTER TABLE ibex..adt ALTER COLUMN gender VARCHAR(10) NOT NULL;
   CREATE NONCLUSTERED INDEX [IX_adt_LastFirstDobGenderSite] ON [dbo].[adt]
   (
	[last] ASC,
	[first] ASC,
	[dob] ASC,
	[gender] ASC,
	[site] ASC
   )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END

IF (NOT EXISTS(SELECT * FROM ibex.information_schema.columns WHERE table_name = 'grt' AND column_name = 'gender' AND data_type = 'varchar' AND character_maximum_length=10)) BEGIN
   ALTER TABLE ibex..grt ALTER COLUMN gender VARCHAR(10) NOT NULL;
END
