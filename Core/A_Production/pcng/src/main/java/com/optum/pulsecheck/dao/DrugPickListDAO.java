package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.dao.DrugDAO;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;

public class DrugPickListDAO extends BaseDAO {
	
	public static List<Drug> findDrugsByName(Site site, String type, String name, int resultLimit) {
		List<Drug> drugs = new ArrayList<>();
		int codeShareSiteId = 1;
		if (type.equals(Drug.TYPE_MEDS)) {
			codeShareSiteId = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.CURRENT_MEDS_PICK_LIST);
		}
		else {
			codeShareSiteId = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.ALLERGY_PICK_LIST);
		}
		String sql = "EXECUTE dbo.pc_picklist_search @limit=?,@name=?,@picklist_type=?,@site=?";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
		  
			stmt.setInt(1, resultLimit);
			stmt.setString(2, name);
			stmt.setString(3, type);
			stmt.setInt(4, codeShareSiteId);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				Drug drug = new Drug(rs.getString("name"));
				drug.setAltName(rs.getString("alt_name"));
				drugs.add(drug);
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return drugs;
	}
	
}