package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.ClinicalPathway;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;

public class ClinicalPathwayDAO extends BaseDAO {
	
	public static List<ClinicalPathway> findClinicalPathwayByName(int siteId, String name, int limit) {
		Site site = SiteDAO.findSiteByNumber(siteId);
		return findClinicalPathwayByName(site, name, limit);
	}
	
	public static List<ClinicalPathway> findClinicalPathwayByName(Site site, String name, int limit) {
		int codeShare = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.SERVICE);
		List<ClinicalPathway> clinicalPathways = new ArrayList<>();
		String sql = "SELECT ";
		if (limit > 0) {
			sql += " TOP "+limit;
		}
		sql += "* "
				+ "FROM cde "
				+ "WHERE site = ? "
				+ "AND type = ? "
				+ "AND STATUS = ? "
				+ "AND grptype IN (SELECT num FROM cde WHERE site = ? AND type = ? AND status = ? AND altcode = ?) "
				+ "AND name LIKE ? "
				+ "ORDER BY CHARINDEX(?, name), name";
		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);
				) {
			int i = 1;
			stmt.setInt(i++, codeShare);
			stmt.setString(i++, "G");
			stmt.setString(i++, ClinicalPathway.STATUS_ACTIVE);
			stmt.setInt(i++, codeShare);
			stmt.setString(i++, "T");
			stmt.setString(i++, "A");
			stmt.setString(i++, "C");
			stmt.setString(i++, "%"+name+"%");
			stmt.setString(i++, name);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				clinicalPathways.add(new ClinicalPathway(rs.getInt("num"),
														 rs.getString("name"),
														 rs.getString("status")));
			}
		} catch (SQLException e) {
			// TODO catch exception
			e.printStackTrace();
		}
		return clinicalPathways;
	}

}
