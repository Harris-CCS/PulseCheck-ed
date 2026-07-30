USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientVitals]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientVitals] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientVitals] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
		siteid TINYINT,
		ibex CHAR(14),
		typeid INT,
		[type] VARCHAR(100),
		value VARCHAR(50),
		[user] INT,
		[date] CHAR(12)

	   /*vssys CHAR(14),
	   vsdia CHAR(14),
	   vsresp CHAR(14),
	   vspain CHAR(14),
	   vspulse CHAR(14),
	   vso2 VARCHAR(50),
	   vstemp CHAR(14) */
) 
AS
BEGIN  
		INSERT INTO @Result
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vssys,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'BP Systolic'
		WHERE
				ibex = @ibex
			AND site = @siteId
		UNION
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vsdia,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'BP Diastolic'
		WHERE
				ibex = @ibex
			AND site = @siteId
		UNION
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vspulse,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'Pulse'
		WHERE
				ibex = @ibex
			AND site = @siteId
		UNION
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vsresp,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'Respiration'
		WHERE
				ibex = @ibex
			AND site = @siteId
		UNION
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vstemp,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'Temperature'
		WHERE
				ibex = @ibex
			AND site = @siteId
		UNION
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vspain,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'Pain'
		WHERE
				ibex = @ibex
			AND site = @siteId
		UNION
		SELECT
			p.site,
			p.ibex,
			vt.id,
			vt.name,
			p.vso2,
			p.vsuser,
			p.vsdate
		FROM
				 pat p
			JOIN vital_types vt ON vt.name = 'O2 Saturation'
		WHERE
				ibex = @ibex
			AND site = @siteId

		-- TODO: Add end tidal, weight, and MAP. MAP and end tidal may be tough because they use multiple values.
		RETURN;
END; 