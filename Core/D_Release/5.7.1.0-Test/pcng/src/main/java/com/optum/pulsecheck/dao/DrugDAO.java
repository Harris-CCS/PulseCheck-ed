package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.apache.commons.lang.StringUtils;

import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.BarcodeDrug;
import com.optum.pulsecheck.model.ComboDrug;
import com.optum.pulsecheck.model.GroupedDrug;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteOptionValue;
import com.optum.pulsecheck.model.SiteOptions;

public class DrugDAO extends BaseDAO {
	public static final int LIMIT = 100;
	public static final String MULTUM = "M";
	public static final String FDB = "F";
	public static final String FDB_CANADA = "1";
	public static final String MEDISPAN = "2";

	// TODO: Get it working for Medispan
	public static List<String> findAlternateNdcs(Site site, List<String> ndcs) {
		List<String> findAlternateNdcs = new ArrayList<>();
		String siteDrugDBVendor = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);
		if (siteDrugDBVendor == MEDISPAN) {

		}
		else {
			String spName = siteDrugDBVendor == MULTUM ? "dbo.pc_vantagerx_get_ndc_match" : "dbo.pc_fdb_get_ndc_match";

			try (
			  Connection conn = getConnection();
			  PreparedStatement stmt = conn.prepareStatement("EXECUTE " + spName + " @ndcs=?,@no_obsoletes='Y'");
			) {
				stmt.setString(1, StringUtils.join(ndcs, ","));
				ResultSet rs = stmt.executeQuery();
				while (rs.next()) {
					findAlternateNdcs.add(rs.getString("ndc_skip"));
				}
			} catch (SQLException e) {
				e.printStackTrace();
			}
		}

		return findAlternateNdcs;
	}

	public static Map<String, String> getRcopiaMapping(Site site, List<String> ndcs) {
		String siteDrugDBVendor = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);

		String mappingProc;
		switch (siteDrugDBVendor) {
			case MULTUM:
				mappingProc = "pc_vantagerx_get_rcopia_mapping";
				break;
			case FDB:
				mappingProc = "pc_fdb_get_rcopia_mapping";
				break;
			case FDB_CANADA:
				mappingProc = "pc_fdb_ca_get_rcopia_mapping";
				break;
			case MEDISPAN:
				mappingProc = "pc_medispan_get_rcopia_mapping";
				break;
			default:
				mappingProc = "";
		}


		Map<String, String> resultMap = new HashMap<>();

		try (
		  Connection conn = getConnection();
		  PreparedStatement stmt = conn.prepareStatement("exec " + mappingProc + " @ndcs=?");
		) {
			stmt.setString(1, StringUtils.join(ndcs, ","));
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				try {
					resultMap.put(rs.getString("ndc"), rs.getString("rcopia"));
				} catch (SQLException e) {
					// TODO handle exception
					e.printStackTrace();
				}
			}
		} catch (SQLException e) {
			e.printStackTrace();
		}

		return resultMap;
	}

	public static List<Drug> findDrugsByName(Site site, String name, int resultLimit) {
		return findDrugsByName(site, name, resultLimit, null, false);
	}

	public static List<Drug> findDrugsByName(Site site, String name, int resultLimit, List<String> drugIds) {
		if (drugIds == null || drugIds.isEmpty()) {
			return new ArrayList<>();
		}
		return findDrugsByName(site, name, resultLimit, drugIds, false);
	}

	public static List<Drug> findDrugsByName(Site site, String name, int resultLimit, boolean erxSearch) {
		return findDrugsByName(site, name, resultLimit, null, erxSearch);
	}

	private static List<Drug> findDrugsByName(Site site, String name, int resultLimit, List<String> drugIds, boolean erxSearch) {
 		List<Drug> drugs = new ArrayList<>();
		try (
		  Connection conn = getConnection();
		  PreparedStatement stmt = conn.prepareStatement("EXECUTE dbo.pc_meds_search @drug_db=?,@limit=?,@med_name=?,@drug_ids=?,@erx_search=?");
		) {
			stmt.setString(1, site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR));
			stmt.setInt   (2, resultLimit);
			stmt.setString(3, name);
			stmt.setString(4, StringUtils.join(drugIds, ","));
			stmt.setInt   (5, ( erxSearch ? 1 : 0 ));
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				drugs.add(new Drug(rs.getString("name")));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}

		return drugs;
	}

	public static List<Drug> findDrugsBySimpleName(Site site, String name, int resultLimit) {
		List<Drug> drugs = new ArrayList<>();
		String siteDrugDBVendor = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);

		String sql = "EXECUTE dbo.pc_simple_meds_search @drug_db=?,@limit=?,@med_name=?";

		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, siteDrugDBVendor);
			stmt.setInt(2, resultLimit);
			stmt.setString(3, name);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				drugs.add(new Drug(rs.getString("name")));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}

		return drugs;
	}

	public static List<Drug> findRestricedDrugsByName(Site site, String name, int resultLimit) {
		List<Drug> drugs = new ArrayList<>();
		String siteDrugDBVendor = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);

		if (siteDrugDBVendor.equals(SiteOptionValue.FDB)) {
			String sql = "EXECUTE dbo.pc_restricted_meds_search @drug_db=?,@limit=?,@med_name=?";

			try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
				stmt.setString(1, siteDrugDBVendor);
				stmt.setInt(2, resultLimit);
				stmt.setString(3, name);
				ResultSet rs = stmt.executeQuery();
				while (rs.next()) {
					drugs.add(new Drug(rs.getString("name")));
				}
			} catch (SQLException e) {
				// TODO Auto-generated catch block
				e.printStackTrace();
			}
		}

		return drugs;
	}

	public static List<BarcodeDrug> findBarcodeDrugsById(Site site, String name, int resultLimit) {
		List<BarcodeDrug> drugs = new ArrayList<>();
    
		String sql = "EXEC dbo.pc_barcode_search @search=?, @limit=?, @site=?, @type=?";
		
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, name);
			stmt.setInt(2, resultLimit);
			stmt.setInt(3, site.getId());
			stmt.setString(4, "code");
			
			ResultSet rs = stmt.executeQuery();
      while (rs.next()) {
        drugs.add(new BarcodeDrug( rs.getString("brand"), rs.getString("barcode")));
      }
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
      drugs.add(new BarcodeDrug("Sql Error", ""));
		}
    return drugs;
  }
  
	public static List<BarcodeDrug> findBarcodeDrugsByName(Site site, String name, int resultLimit) {
		List<BarcodeDrug> drugs = new ArrayList<>();
    
		String sql = "EXEC dbo.pc_barcode_search @search=?, @limit=?, @site=?, @type=?";
		
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, name);
			stmt.setInt(2, resultLimit);
			stmt.setInt(3, site.getId());
			stmt.setString(4, "name");
			
			ResultSet rs = stmt.executeQuery();
      
      String barcodeName = "";
      int barcodeCode = 0;
      while (rs.next()) {
        drugs.add(new BarcodeDrug(rs.getString("brand"), rs.getString("barcode")));
      }
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
      drugs.add(new BarcodeDrug("Sql Error", ""));
		}
    return drugs;
  }
  
	public static List<ComboDrug> findComboDrugsByName(Site site, String name, int resultLimit) {
		List<ComboDrug> drugs = new ArrayList<>();
    
		String sql = "EXECUTE dbo.pc_combo_meds_search @med_name=?, @limit=?, @site=?";
		
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, name);
			stmt.setInt(2, resultLimit);
			stmt.setInt(3, site.getId());
			
			ResultSet rs = stmt.executeQuery();
      
      String comboName = "";
      int comboCode = 0;
      List<String> comboInfo = new ArrayList<String>();
      while (rs.next()) {
        int checkCode = rs.getInt("code");
        if (comboCode != checkCode) {
          if (comboInfo.size() > 0) {
            drugs.add(new ComboDrug(comboName, comboCode, comboInfo.toArray(new String[comboInfo.size()])));
          }
          comboName = rs.getString("med_name");
          comboCode = checkCode;
          comboInfo = new ArrayList<String>();
        }
        String drug = rs.getString("drug_name") + "";
        String dose = rs.getString("dose") + "";
        String unit = rs.getString("unit_name");
        if (unit == null) unit = rs.getString("unit") + "";
				if (dose.trim().length() > 0) {
					drug += " - Dose: " + dose.trim() + " " + unit.trim();
				}
        comboInfo.add(drug);
      }
      drugs.add(new ComboDrug(comboName, comboCode, comboInfo.toArray(new String[comboInfo.size()])));
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
      drugs.add(new ComboDrug("Sql Error", 0, new String[0]));
		}
		
		return drugs;
	}

	public static List<GroupedDrug> findGroupedDrugsByName(Site site, String name, int resultLimit) {
		List<GroupedDrug> drugs = new ArrayList<>();

		String sql = "EXECUTE dbo.pc_grouped_meds_search @limit=?, @med_name=?, @site=?";

		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, resultLimit);
			stmt.setString(2, name);
			stmt.setInt(3, site.getId());

			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				String groupInfo = rs.getString("group_name");
				if (rs.getString("dose").trim().length() > 0) {
					groupInfo += " - Dose: " + rs.getString("dose") + " " + rs.getString("unit");
				}
				drugs.add(new GroupedDrug(rs.getString("med_name"), rs.getInt("group_num"), groupInfo, rs.getInt("group_id")));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}

		return drugs;
	}
}

