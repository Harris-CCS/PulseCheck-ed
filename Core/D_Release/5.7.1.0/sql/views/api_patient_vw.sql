USE [ibex]
GO

/****** Object:  View [api].[patient_vw]    Script Date: 10/25/2017 7:30:13 PM ******/
IF EXISTS(select * FROM sys.views where name = 'patient_vw') BEGIN DROP VIEW [api].[patient_vw] END
GO

/****** Object:  View [api].[patient_vw]    Script Date: 10/25/2017 7:30:13 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW [api].[patient_vw] AS
       SELECT 
			  SubQuery.site
			 ,SubQuery.ibex
             ,medrec 
			 ,acctnum
             ,person
			 ,SubQuery.zip
			 ,paycode
             ,CASE enterprise_id 
                    WHEN 'M' THEN medrec
                    WHEN 'P' THEN person
                    ELSE medrec
             END as enterprise_id
			 ,gender
			 ,lname
			 ,fname
			 ,mname
			 ,suffix
			 ,age
			 ,ageunits
			 ,SubQuery.dept
			 ,SubQuery.ward
			 ,SubQuery.ward2
			 ,SubQuery.bed
			 ,doctor
			 ,d1.[init] as [doctorinit]
			 ,firstdoctor
			 ,d8.[init] as [firstdoctorinit]
			 ,resident
			 ,d2.[init] as [residentinit]
			 ,extender
			 ,d3.[init] as [extenderinit]
			 ,drextender
			 ,d4.[init] as [drextenderinit]
			 ,primarynurse
			 ,d5.[init] as [primarynurseinit]
			 ,case when care_coordinator is null then 0 else care_coordinator end as care_coordinator
			 ,d6.[init] as [care_coordinatorinit]
			 ,scribe
			 ,d7.[init] as [scribeinit]
			 ,eun
			 ,i1.[name] AS [urgname]
			 ,i1.[misc] AS [urgcolorcode]
			 ,lu1.[name] AS [urgcolorname]
			 ,lu1.[value1] AS [urgcolorval1]
			 ,lu1.[value2] AS [urgcolorval2]
			 ,exittype AS [dispocode]
			 ,exitcode AS [dispoloc]
			 ,i2.[name] AS [dispocodename]
			 ,i3.[name] AS [dispolocname]
			 ,ord0
			 ,ord1
			 ,ord2
			 ,ord3
			 ,ord4
			 ,ord10
			 ,ord11
			 ,ord12
			 ,ord13
			 ,ord14
			 ,ord15
			 ,ord20
			 ,ord21
			 ,ord22
			 ,ord23
			 ,ord25
			 ,ord26
			 ,ord27
			 ,ord29
			 ,ord30
			 ,ord46
			 ,ord47
			 ,ord56
			 ,complaint
			 ,last_visit
			 ,readmit
			 ,SubQuery.deptdate
			 ,[dbo].[fnTimeDiffMinutes](SubQuery.deptdate) AS [losmins]
			 ,dob
			 ,ssn
			 ,[language] AS [languagecode]
			 ,i4.[name] AS [languagename]
			 ,[ethnicity] AS [ethnicitycode]
			 ,i5.[name] AS [ethnicityname]
			 ,vitalindicator
			 ,vitalcolorcode
			 ,height
			 ,[weight]
       FROM (
             SELECT
					a.[site]
					,a.[ibex]
                    ,medrec 
					,acctnum
                    ,person
					,a.zip
					,paycode
                    ,[dbo].[fnGetOrgOption](b.site, 'VISIT_HIST_ID') AS enterprise_id
					,b.[urgcs]
					,b.[exitcs]
					,b.[langcs]
					,b.[ethnicitycs]
					,a.[gender]
					,CASE WHEN a.ord31 = 'Y' THEN 'xxx' ELSE a.[lname] END AS [lname]
					,CASE WHEN a.ord31 = 'Y' THEN 'xxx' ELSE a.[fname] END AS [fname]
					,CASE WHEN a.ord31 = 'Y' THEN '' ELSE a.[mname] END AS [mname]
					,CASE WHEN a.ord31 = 'Y' THEN '' ELSE a.[suffix] END AS [suffix]
					,a.[age]
					,a.[ageunits]
					,a.[dept]
					,a.[ward]
					,a.[ward2]
					,a.[bed]
					,a.[doctor]
					,a.[firstdoctor]
					,a.[resident]
					,a.[extender]
					,a.[drextender]
					,a.[primarynurse]
					,a.[care_coordinator]
					,a.[scribe]
					,a.[eun]
					,a.[exitcode]
					,a.[exittype]
					,a.[ord0]
					,a.[ord1]
					,a.[ord2]
					,a.[ord3]
					,a.[ord4]
					,a.[ord10]
					,a.[ord11]
					,a.[ord12]
					,a.[ord13]
					,a.[ord14]
					,a.[ord15]
					,a.[ord20]
					,a.[ord21]
					,a.[ord22]
					,a.[ord23]
					,a.[ord25]
					,a.[ord26]
					,a.[ord27]
					,a.[ord29]
					,a.[ord30]
					,a.[ord46]
					,a.[ord47]
					,a.[ord56]
					,a.[complaint]
					,a.[last_visit]
					,a.[readmit]
					,a.[deptdate]
					,a.[dob]
					,a.[ssn]
					,a.[language]
					,a.[ethnicity],
					CASE WHEN vsdate IS NOT NULL AND LEN(vsdate) > 0 THEN 'V' ELSE '' END AS [vitalindicator],
					CASE 
						WHEN 2 IN (ord11, ord12, ord13, ord14, ord15, ord23, vsmaplevel, vsendtidallevel) THEN 'R'
						WHEN 4 IN (ord11, ord12, ord13, ord14, ord15, ord23, vsmaplevel, vsendtidallevel) THEN 'R'
						WHEN 6 IN (ord11, ord12, ord13, ord14, ord15, ord23, vsmaplevel, vsendtidallevel) THEN 'R'
						WHEN 1 IN (ord11, ord12, ord13, ord14, ord15, ord23, vsmaplevel, vsendtidallevel) THEN 'Y' 
						WHEN 3 IN (ord11, ord12, ord13, ord14, ord15, ord23, vsmaplevel, vsendtidallevel) THEN 'Y' 
						WHEN 5 IN (ord11, ord12, ord13, ord14, ord15, ord23, vsmaplevel, vsendtidallevel) THEN 'Y'
						WHEN vsdate IS NOT NULL AND LEN(vsdate)> 0 THEN 'X'
						ELSE '' END AS [vitalcolorcode]
					,a.height
					,a.[weight]
             FROM [dbo].[pat] a
             INNER JOIN dbo.org b ON a.[site] = b.[site]
             WHERE b.opts IS NOT NULL
			 AND b.[status] = 'A'
       ) AS SubQuery

	   -- Caregiver information
	   LEFT JOIN [dbo].[drs] d1 ON SubQuery.doctor = d1.num
	   LEFT JOIN [dbo].[drs] d2 ON SubQuery.resident = d2.num
	   LEFT JOIN [dbo].[drs] d3 ON SubQuery.extender = d3.num
	   LEFT JOIN [dbo].[drs] d4 ON SubQuery.drextender = d4.num
	   LEFT JOIN [dbo].[drs] d5 ON SubQuery.primarynurse = d5.num
	   LEFT JOIN [dbo].[drs] d6 ON SubQuery.care_coordinator = d6.num
	   LEFT JOIN [dbo].[drs] d7 ON SubQuery.scribe = d7.num
	   LEFT JOIN [dbo].[drs] d8 ON SubQuery.firstdoctor = d8.num

	   -- Urgency color and code information
	   LEFT JOIN [dbo].[idx] i1 ON SubQuery.urgcs = i1.[site] AND i1.[type] = 'Z' AND SubQuery.eun = i1.[id]
	   LEFT JOIN [dbo].[lu_codes] lu1 ON i1.[misc] = lu1.[pc_id] AND lu1.[type] = 'COLOR'

	   -- Dispo code information
	   LEFT JOIN [dbo].[idx] i2 ON SubQuery.exitcs = i2.[site] AND i2.[type] = 'ET' AND SubQuery.exittype = i2.[id]

	   -- Dispo loc information
	   LEFT JOIN [dbo].[idx] i3 ON SubQuery.exitcs = i3.[site] AND i3.[type] = 'E' AND SubQuery.exitcode = i3.[id]

	   -- Language information
	   LEFT JOIN [dbo].[idx] i4 ON SubQuery.langcs = i4.[site] AND i4.[type] = 'L' AND SubQuery.[language] = i4.[id]

	   -- Ethnicity information
	   LEFT JOIN [dbo].[idx] i5 ON SubQuery.ethnicitycs = i5.[site] AND i5.[type] = 'EC' AND SubQuery.[ethnicity] = i5.[id]
