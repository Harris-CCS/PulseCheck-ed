IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'permission'))
begin
	/****** Object:  Table [dbo].[permission]    Script Date: 6/26/2017 3:17:49 PM ******/
	SET ANSI_NULLS ON

	SET QUOTED_IDENTIFIER ON

	SET ANSI_PADDING ON

	CREATE TABLE [dbo].[permission](
		[id] [int] IDENTITY(1,1) NOT NULL,
		[name] [varchar](20) NOT NULL,
		[position] [tinyint] NOT NULL,
		[description] [varchar](50) NULL,
	 CONSTRAINT [PK_permission] PRIMARY KEY CLUSTERED 
	(
		[id] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]


	SET ANSI_PADDING OFF

	/****** Object:  Index [permission_name_idx]    Script Date: 6/26/2017 3:18:02 PM ******/
	CREATE UNIQUE NONCLUSTERED INDEX [permission_name_idx] ON [dbo].[permission]
	(
		[name] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

	CREATE UNIQUE NONCLUSTERED INDEX [permission_position_idx] ON [dbo].[permission]
	(
		[position] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

	INSERT INTO permission VALUES
	('PHYSICIAN_CHART', 1, 'Physician Charts'),
	('NURSE_CHART', 2, 'Nurse Charts'),
	('ORDERS', 3, 'Orders'),
	('MY_PATIENTS', 4, 'My Patients'),
	('PULSECHECK', 5, 'PulseCheck&#174;'),
	('CHANGE_PATIENT', 6, 'Change Patient'),
	('TRIAGE', 7, 'Triage'),
	('TRANSFER', 8, 'Transfer'),
	('DISPOSITION', 9, 'Disposition'),
	('CHANGE_SHIFT', 10, 'Change Shift'),
	('CHART_ARCHIVE', 11, 'Chart Archive'),
	('EDUCATION', 12, 'Education'),
	('DOCTORS', 13, 'Doctors'),
	('NURSES', 14, 'Nurses'),
	('ASSOCIATES', 15, 'Associates'),
	('ADMINISTRATORS', 16, 'Administrators'),
	('CODES', 17, 'Codes'),
	('BEDS', 18, 'Beds'),
	('DEVICES', 19, 'Devices'),
	('PERMISSIONS', 20, 'Permissions'),
	('SITES', 21, 'Sites'),
	('PREF_DIAGNOSIS', 22, 'Preferred Diagnosis'),
	('TERMINALS', 23, 'Terminals'),
	('CHANGE_SITE', 24, 'Change Site'),
	('MAIL', 25, 'Mail'),
	('INTERFACES', 26, 'Interfaces'),
	('SIGNATURES', 27, 'Signatures'),
	('ADDRESS_BOOK', 28, 'Address Book'),
	('SECURITY_TOKENS', 29, 'Security Tokens'),
	('CPT_CODES', 30, 'CPT Codes'),
	('VISIT_HISTORY', 31, 'Visit History'),
	('PRESCRIPTIONS', 32, 'Prescriptions'),
	('INSTRUCTIONS_ADMIN', 33, 'Instructions Admin'),
	('CHARGE_RN_VIEW', 34, 'Charge RN View'),
	('ON_CALL_LIST', 35, 'On Call List'),
	('BED_CONTROL', 36, 'Bed Control'),
	('CHART_CODING', 37, 'Chart Coding'),
	('SERVICES', 38, 'Services'),
	('INSTRUCTIONS', 39, 'Instructions'),
	('SVC_SEARCH_RPT', 40, 'SVC - Searchable Report'),
	('MANAGEMENT_RPTS', 41, 'Management Reports'),
	('USAGE_RPTS', 42, 'Usage Reports'),
	('FORTY_EIGHT_HRS_RPT', 43, '48 Hour Returns'),
	('DOC_STATUS_RPTS', 44, 'Documentation Status'),
	('JOINT_COMM_LOG_RPT', 45, 'Joint Commission Log'),
	('MULTI_CHART_PRT_RPT', 46, 'Multiple Chart Print'),
	('EVENT_TRACKING_RPT', 47, 'Event Tracking'),
	('SYSTEM_STATUS_RPT', 48, 'System Status'),
	('PATIENT_NOTES', 49, 'Patient Notes'),
	('COMMENTS', 50, 'Comments'),
	('OCCUPANCY_RPT', 51, 'Occupancy Report'),
	('RISK_RPTS', 52, 'Risk Reports'),
	('CHARGE_RPTS', 53, 'Charge Reports'),
	('UPDATE_ARCHIVE', 54, 'Update Archive'),
	('CHART_ADMIN_VIEW', 55, 'Chart Admin/View'),
	('IMAGING', 56, 'Imaging'),
	('FORMS', 57, 'Forms'),
	('FAX_RPTS', 58, 'Fax Reports'),
	('EDIT_FORMS', 59, 'Edit Forms'),
	('SUMMARY_RPT', 60, 'Summary Report'),
	('ORYX_RPT', 61, 'ORYX Report'),
	('TRACKING_BOARD', 62, 'Tracking Board'),
	('REPORT_EXTRACT', 63, 'Report Extract'),
	('INACTIVATE_PATIENTS', 64, 'Inactivate Patients'),
	('PASSIVE_TRACKING', 65, 'Passive Tracking'),
	('DOT_TRIAGE', 66, 'DOT Triage'),
	('GREET', 67, 'Greet'),
	('TRIAGE_APPEND', 68, 'Triage Append'),
	('AMBULANCE', 69, 'Ambulance'),
	('WITHDRAW_CONSENT', 70, 'Withdraw Consent'),
	('FINAL_DIAGNOSIS', 71, 'Final Diagnosis'),
	('PLUGIN_RPTS', 72, 'Plugin Reports'),
	('FAX_ADMIN', 73, 'Fax Admin'),
	('PATIENT_DOCUMENTS', 74, 'Patient Documents'),
	('CHANGE_DEPT', 75, 'Change Dept'),
	('MEDICATION_SVC', 76, 'Medication Services'),
	('VIEW_PAT_NAME', 77, 'View Patient Name'),
	('VIEW_COMPLAINT', 78, 'View Complaint'),
	('UAT', 79, 'UAT'),
	('UAT_ADMIN', 80, 'UAT Admin'),
	('PRINT_QUEUE', 81, 'Print Queue'),
	('FLOWSHEET', 82, 'Flowsheet'),
	('CALL_BACK', 83, 'Call Back'),
	('UAT_OVERRIDES_RPT', 84, 'UAT Overrides'),
	('UAT_STATUS_EXT_RPT', 85, 'UAT Status Extract'),
	('MED_BARCODE_MAPPING', 86, 'Medication Barcode Mapping'),
	('PICISPEN', 87, 'PicisPen'),
	('ADT_MATCH', 88, 'ADT Match'),
	('INTERPRETATION_RPTS', 89, 'Interpretation Reports'),
	('PHYSICIAN_DESK_RPT', 90, 'Physician Desktop'),
	('STAFF_RPTS', 91, 'Staff Reports'),
	('SVC_LOS_RPTS', 92, 'Service LOS Reports'),
	('RULES_RPTS', 93, 'Rules Reports'),
	('RECORD_CHANGES', 94, 'Record Changes'),
	('RECORD_CHANGES_RPT', 95, 'Record Changes'),
	('CO_SIGN', 96, 'Co-Sign'),
	('PASSWORD_ADMIN', 97, 'Password Admin'),
	('ADMISSION_REQUEST', 98, 'Admission Request'),
	('AUDIT_CHART_VIEWS', 99, 'Audit Chart Views'),
	('HIS_HISTORY', 100, 'HIS History'),
	('UPLOADS', 101, 'Uploads'),
	('TRANSCRIPTION', 102, 'Transcription'),
	('PHYSICIAN_PROD_RPT', 103, 'Physician Productivity'),
	('MED_RECONCILIATION', 104, 'Medication Reconciliation'),
	('CORE_MEASURES_RPT', 105, 'Core Measures'),
	('CALL_IN', 106, 'Call In'),
	('CAREBRIDGE', 107, 'CareBridge'),
	('CAREBRIDGE_OVERRIDE', 108, 'CareBridge Override Rationale'),
	('ERX', 109, 'e-Prescribing'),
	('ALLERGIES', 110, 'Allergies'),
	('DOSING_OVERRIDE', 111, 'Dosing Override'),
	('MY_TASKS', 112, 'My Tasks'),
	('MEANINGFUL_USE_RPT', 113, 'Meaningful Use reports'),
	('PROBLEM_LIST', 114, 'Problem List'),
	('DASHBOARDS', 115, 'Dashboards'),
	('CHART_EDIT_POST_SIGN', 116, 'Chart edits post-signature'),
	('PATIENT_LIST_RPT', 117, 'Patient List Report'),
	('SCRIBE', 118, 'Scribe'),
	('CHANGE_REQUEST_RPT', 119, 'Change Request Report'),
	('DIRECT_MESSAGING', 120, 'Direct Messaging'),
	('CARE_COORD_REQUEST', 121, 'Care Coordinator Request'),
	('CARE_COORD_CHART', 122, 'Care Coordinator Charts'),
	('LAC_AUDIT_RPT', 123, 'LAC Audit Report')
END