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

public class CurrentMedsPickListDAO extends BaseDAO {
	
	public static List<Drug> findDrugsByName(Site site, String name) {
		List<Drug> drugs = new ArrayList<>();
		String sql = " SELECT TOP " + DrugDAO.LIMIT + " start.med_name,start.alt_name, 0 AS temp FROM (";
		sql += " SELECT DISTINCT TOP " + DrugDAO.LIMIT + " med_name,alt_name FROM ibex..med_picklist";
		sql += " WHERE site = ? AND (med_name LIKE ? OR alt_name LIKE ?) ORDER BY med_name) AS start";
		sql += " UNION SELECT TOP " + DrugDAO.LIMIT + " middle.med_name,middle.alt_name, 1 AS temp FROM (";
		sql += " SELECT DISTINCT TOP " + DrugDAO.LIMIT + " med_name,alt_name FROM ibex..med_picklist";
		sql += " WHERE site = ? AND med_name LIKE ? AND med_name NOT LIKE ? ORDER BY med_name) AS middle ORDER BY temp";
		try (Connection conn = getConnection();
		    PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.CURRENT_MEDS_PICK_LIST));
			stmt.setString(2, escapeWildcards(name) + "%");
			stmt.setString(3, escapeWildcards(name) + "%");
			stmt.setInt(4, site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.CURRENT_MEDS_PICK_LIST));
			stmt.setString(5, "%" + escapeWildcards(name) + "%");
			stmt.setString(6, escapeWildcards(name) + "%");
			ResultSet rs = stmt.executeQuery();
			int count = 0;
			while (rs.next()) {
				if (++count == DrugDAO.LIMIT) {
					break;
				}
				Drug drug = new Drug(rs.getString("med_name"));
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