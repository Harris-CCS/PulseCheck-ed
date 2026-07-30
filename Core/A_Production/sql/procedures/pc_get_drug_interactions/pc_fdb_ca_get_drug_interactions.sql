GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_drug_interactions') DROP PROCEDURE pc_fdb_ca_get_drug_interactions;
GO

CREATE PROCEDURE [dbo].[pc_fdb_ca_get_drug_interactions]
  @drugs  VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  declare @drug_list table(ROUTED_GEN_ID numeric(8, 0))
  declare @routed_gen_ddi_mapping table(ROUTED_GEN_ID numeric(8, 0),DDI_CODEX numeric(5, 0))
  declare @int    table(d1_routed_gen numeric(8, 0),d1_ddi numeric(5, 0),d2_routed_gen numeric(8, 0))

  insert into @drug_list
  SELECT DISTINCT id
  FROM dbo.split(left(@drugs,8000), ',')

  insert into @routed_gen_ddi_mapping
  SELECT distinct rg.ROUTED_GEN_ID, ddi.DDI_CODEX
  from fdb_ca.dbo.RRTGNGC0_RTD_GEN_GCNSEQNO_LNK rg
  inner join @drug_list drug_list on drug_list.ROUTED_GEN_ID=rg.ROUTED_GEN_ID
  inner join fdb_ca.dbo.RADIMGC4_GCNSEQNO_LINK ddi on ddi.GCN_SEQNO=rg.GCN_SEQNO

  insert into @int
  SELECT 
        drug_1.ROUTED_GEN_ID as d1_routed_gen
      , drug_1.DDI_CODEX     as d1_ddi
      , drug_2.ROUTED_GEN_ID as d2_routed_gen
  FROM @routed_gen_ddi_mapping drug_1
  inner JOIN @routed_gen_ddi_mapping drug_2 ON drug_2.DDI_CODEX = ( 32000 - drug_1.DDI_CODEX )

  -- The returned 'sev' value (DDI_SEL) requires mapping to values used within PulseCheck
  SELECT
    'R' + RIGHT('0000000' + cast([int].d1_routed_gen as varchar(8)), 8) AS drug_id_1,
    'R' + RIGHT('0000000' + cast([int].d2_routed_gen as varchar(8)), 8) AS drug_id_2,
    [int].d1_ddi,
    CASE 
      WHEN r5.DDI_SL = 9 THEN 5
      WHEN r5.DDI_SL = 3 THEN 6
      WHEN r5.DDI_SL = 2 THEN 7
      WHEN r5.DDI_SL = 1 THEN 8
    END as severity_id
  FROM @int [int]
  LEFT JOIN fdb_ca.dbo.RADIMMA5_MSTR r5 ON r5.DDI_CODEX = [int].d1_ddi

  RETURN;
END;