USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientDetails]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientDetails] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientDetails] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	   siteid TINYINT,
       medrec VARCHAR(20),
	   acctnum VARCHAR(14),
       person VARCHAR(20),
	   zip VARCHAR(10),
	   paycode VARCHAR(10),
       enterpriseId VARCHAR(20),
       gender CHAR(1),
       lname VARCHAR(35),
       fname VARCHAR(35),
       mname CHAR(20),
       suffix CHAR(4),
	   age TINYINT,
	   ageunits CHAR(1),
	   dept CHAR(4),
	   ward CHAR(8),
	   ward2 CHAR(8),
	   bed CHAR(12),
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
	   eun VARCHAR(5),
	   urgname VARCHAR(40),
	   urgcolorcode VARCHAR(160),
	   urgcolorname VARCHAR(50),
	   urgcolorval1 VARCHAR(50),
	   urgcolorval2 VARCHAR(50),
	   dispocode CHAR(4),
	   dispoloc VARCHAR(4),
	   dispocodename VARCHAR(50),
	   dispolocname VARCHAR(50),
	   ord0 CHAR(1),
	   ord1 CHAR(1),
	   ord2 CHAR(1),
	   ord3 CHAR(1),
	   ord4 CHAR(1),
	   ord10 CHAR(1),
	   ord11 CHAR(1),
	   ord12 CHAR(1),
	   ord13 CHAR(1),
	   ord14 CHAR(1),
	   ord15 CHAR(1),
	   ord20 CHAR(1),
	   ord21 CHAR(1),
	   ord22 CHAR(1),
	   ord23 CHAR(1),
	   ord25 CHAR(1),
	   ord26 CHAR(1),
	   ord27 CHAR(1),
	   ord29 CHAR(1),
	   ord30 CHAR(1),
	   ord46 CHAR(1),
	   ord47 CHAR(1),
	   ord56 CHAR(1),
	   complaintcode CHAR(1),
	   complaint VARCHAR(80),
	   last_visit INT,
	   readmit CHAR(1),
       ibex CHAR(14),
	   deptdate CHAR(12),
	   losmins INT,
	   dob CHAR(8),
	   ssn CHAR(9),
	   [languagecode] CHAR(10),
	   [languagename] CHAR(40),
	   [ethnicitycode] CHAR(10),
	   [ethnicityname] CHAR(40),
	   vitalindicator CHAR(1),
	   vitalcolorcode CHAR(1),
	   height NUMERIC(6, 2),
	   [weight] NUMERIC(6, 2),
	   alldone BIT
) 
AS
BEGIN  
	INSERT INTO @Result
		SELECT
			@siteId,
			medrec,
			acctnum,
			person,
			zip,
			paycode,
			enterprise_id,
			gender,
			lname,
			fname,
			mname,
			suffix,
			age,
			ageunits,
			dept,
			ward,
			ward2,
			bed,
			doctor,
			doctorinit,
			firstdoctor,
			firstdoctorinit,
			resident,
			residentinit,
			extender,
			extenderinit,
			drextender,
			drextenderinit,
			primarynurse,
			primarynurseinit,
			isnull(care_coordinator, 0),
			care_coordinatorinit,
			scribe,
			scribeinit,
			eun,
			urgname,
			urgcolorcode,
			urgcolorname,
			urgcolorval1,
			urgcolorval2,
			dispocode,
			dispoloc,
			dispocodename,
			dispolocname,
			ord0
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
			,ord56,
			ord10 as [complaintcode],
			complaint,
			last_visit,
			readmit,
			ibex,
			deptdate,
			losmins,
			dob,
			ssn,
			languagecode,
			languagename,
			ethnicitycode,
			ethnicityname,
			vitalindicator,
			vitalcolorcode,
			height,
			[weight],
			[dbo].[fnAllOrdersDone](site, ibex)
		FROM
			[api].[patient_vw]
		WHERE
				site = @siteId
			AND ibex = @ibex

       RETURN;
END; 