USE [IBEX]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientEncounters]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientEncounters] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientEncounters] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	   siteid TINYINT,
	   sitename CHAR(40),
	   ibex CHAR(14),
	   acctnum CHAR(14),
	   complaint VARCHAR(80),
	   complaintcode CHAR(1),
	   diagnosis VARCHAR(80),
	   dispocode CHAR(4),
	   dispoloc VARCHAR(4),
	   dispocodename VARCHAR(50),
	   dispolocname VARCHAR(50),
	   doctor INT,
	   doctorinit CHAR(4),
	   firstdoctor INT,
	   firstdoctorinit CHAR(4),
	   resident INT,
	   residentinit CHAR(4),
	   extender INT,
	   extenderinit CHAR(4),
	   drextender INT,
	   drextenderinit CHAR(4),
	   primarynurse INT,
	   primarynurseinit CHAR(4),
	   carecoordinator INT,
	   carecoordinatorinit CHAR(4),
	   scribe INT,
	   scribeinit CHAR(4),
	   firstresident INT,
	   firstresidentinit CHAR(4),
	   firstdrextender INT,
	   firstdrextenderinit CHAR(4)
) 
AS
BEGIN
		-- Determine how encounters are linked
		DECLARE @acrossField CHAR(1) = (SELECT [dbo].[fnGetOrgOption](@siteId, 'VISIT_HIST_ID'));

		-- Determine if this site shares information with other sites
		DECLARE @siteSharing CHAR(1) = (SELECT siteshare FROM org WHERE site = @siteId);

		-- Set which sites we will look at for encounters
		DECLARE @shareSites TABLE (site TINYINT);
		IF (@siteSharing = 'Y')
		BEGIN
			INSERT INTO @shareSites
			SELECT
				site
			FROM
				org
			WHERE
				siteshare = 'Y'
		END
		ELSE
		BEGIN		
			INSERT INTO @shareSites VALUES (@siteId);
		END

		DECLARE @allVisits TABLE (site TINYINT, ibex CHAR(14));

		-- Linking encounters using person ID
		IF (@acrossField = 'P') 
		BEGIN
			DECLARE @personId VARCHAR(20) = (
				SELECT TOP 1 person FROM (
					SELECT person FROM pat WHERE site = @siteId AND ibex = @ibex
					UNION
					SELECT person FROM hst WHERE site = @siteId AND ibex = @ibex
				) d
			);

			-- Look up information using person ID
			IF (@personId IS NOT NULL AND LEN(LTRIM(RTRIM(@personId))) > 0)
			BEGIN
				INSERT INTO @allVisits
				SELECT p.site, p.ibex FROM pat p JOIN @shareSites s ON p.site = s.site WHERE p.person = @personId
				UNION
				SELECT p.site, p.ibex FROM hst p JOIN @shareSites s ON p.site = s.site WHERE p.person = @personId
			END
		END
		ELSE
		-- Linking encounters using medical record number
		BEGIN
			DECLARE @medrec VARCHAR(20) = (
				SELECT TOP 1 medrec FROM (
					SELECT medrec FROM pat WHERE site = @siteId AND ibex = @ibex
					UNION
					SELECT medrec FROM hst WHERE site = @siteId AND ibex = @ibex
				) d
			);

			-- Look up information using medical record number
			IF (@medrec IS NOT NULL AND LEN(LTRIM(RTRIM(@medrec))) > 0)
			BEGIN
				INSERT INTO @allVisits
				SELECT p.site, p.ibex FROM pat p JOIN @shareSites s ON p.site = s.site WHERE p.medrec = @medrec
				UNION
				SELECT p.site, p.ibex FROM hst p JOIN @shareSites s ON p.site = s.site WHERE p.medrec = @medrec
			END
		END

		-- Add current visit if we didn't already find it.
		IF ((SELECT 1 FROM @allVisits WHERE site = @siteId AND ibex = @ibex) IS NULL)
		BEGIN
			INSERT INTO @allVisits VALUES (@siteId, @ibex);
		END

		-- Now pull details from pat and hst
		INSERT INTO @Result
		SELECT
			p.site,
			o.name,
			p.ibex,
			acctnum,
			complaint,
			ord10 as complaintcode,
			p.diagnosis,
			p.exittype AS [dispocode],
			p.exitcode AS [dispoloc],
			i2.[name] AS [dispocodename],
			i3.[name] AS [dispolocname]
			,p.doctor
			,d1.[init] as [doctorinit]
			,firstdoctor
			,d8.[init] as [firstdoctorinit]
			,p.resident
			,d2.[init] as [residentinit]
			,p.extender
			,d3.[init] as [extenderinit]
			,p.drextender
			,d4.[init] as [drextenderinit]
			,p.primarynurse
			,d5.[init] as [primarynurseinit]
			,ISNULL(p.care_coordinator, 0)
			,d6.[init] as [care_coordinatorinit]
			,ISNULL(p.scribe, 0)
			,d7.[init] as [scribeinit]
			,0 AS [firstresident]
			,NULL AS [firstresidentinit]
			,0 AS [firstdrextender]
			,NULL AS [firstdrextenderinit]
		FROM
				 pat p
			JOIN @allVisits v ON p.site = v.site AND p.ibex = v.ibex
			JOIN [dbo].[org] o ON p.site = o.site
		    LEFT JOIN [dbo].[idx] i2 ON o.exitcs = i2.[site] AND i2.[type] = 'ET' AND p.exittype = i2.[id]
		    LEFT JOIN [dbo].[idx] i3 ON o.exitcs = i3.[site] AND i3.[type] = 'E' AND p.exitcode = i3.[id]
		    LEFT JOIN [dbo].[drs] d1 ON p.doctor = d1.num
		    LEFT JOIN [dbo].[drs] d2 ON p.resident = d2.num
		    LEFT JOIN [dbo].[drs] d3 ON p.extender = d3.num
		    LEFT JOIN [dbo].[drs] d4 ON p.drextender = d4.num
		    LEFT JOIN [dbo].[drs] d5 ON p.primarynurse = d5.num
		    LEFT JOIN [dbo].[drs] d6 ON p.care_coordinator = d6.num
		    LEFT JOIN [dbo].[drs] d7 ON p.scribe = d7.num
		    LEFT JOIN [dbo].[drs] d8 ON p.firstdoctor = d8.num
		UNION
		SELECT
			p.site,
			o.name,
			p.ibex,
			acctnum,
			complaint,
			NULL,
			p.diagnosis,
			p.exittype AS [dispocode],
			p.exitcode AS [dispoloc],
			i2.[name] AS [dispocodename],
			i3.[name] AS [dispolocname]
			,p.doctor
			,d1.[init] as [doctorinit]
			,p.firstdoctor
			,d8.[init] as [firstdoctorinit]
			,p.resident
			,d2.[init] as [residentinit]
			,p.extender
			,d3.[init] as [extenderinit]
			,p.drextender
			,d4.[init] as [drextenderinit]
			,p.primarynurse
			,d5.[init] as [primarynurseinit]
			,ISNULL(p.care_coordinator, 0)
			,d6.[init] as [care_coordinatorinit]
			,ISNULL(p.scribe, 0)
			,d7.[init] as [scribeinit]
			,p.firstresident AS [firstresident]
			,d9.[init] AS [firstresidentinit]
			,p.firstdrextender AS [firstdrextender]
			,d10.[init] AS [firstdrextenderinit]
		FROM
				 hst p
			JOIN @allVisits v ON p.site = v.site AND p.ibex = v.ibex
			JOIN [dbo].[org] o ON p.site = o.site
		    LEFT JOIN [dbo].[idx] i2 ON o.exitcs = i2.[site] AND i2.[type] = 'ET' AND p.exittype = i2.[id]
		    LEFT JOIN [dbo].[idx] i3 ON o.exitcs = i3.[site] AND i3.[type] = 'E' AND p.exitcode = i3.[id]
		    LEFT JOIN [dbo].[drs] d1 ON p.doctor = d1.num
		    LEFT JOIN [dbo].[drs] d2 ON p.resident = d2.num
		    LEFT JOIN [dbo].[drs] d3 ON p.extender = d3.num
		    LEFT JOIN [dbo].[drs] d4 ON p.drextender = d4.num
		    LEFT JOIN [dbo].[drs] d5 ON p.primarynurse = d5.num
		    LEFT JOIN [dbo].[drs] d6 ON p.care_coordinator = d6.num
		    LEFT JOIN [dbo].[drs] d7 ON p.scribe = d7.num
		    LEFT JOIN [dbo].[drs] d8 ON p.firstdoctor = d8.num		
			LEFT JOIN [dbo].[drs] d9 ON p.firstresident = d9.num
			LEFT JOIN [dbo].[drs] d10 ON p.firstdrextender = d10.num	
		RETURN;
END; 