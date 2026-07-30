package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.HashMap;
import java.util.Map;

import com.optum.pulsecheck.model.SiteCodeShare;

public class SiteCodeShareDAO extends BaseDAO {
	
	public static SiteCodeShare getAllCodeShares(int siteId) {
		String sql = "SELECT * FROM code_share WHERE site=?";
	    SiteCodeShare codeShare = new SiteCodeShare(siteId);
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql)) {
			stmt.setInt(1, siteId);
			stmt.execute();
			try (ResultSet rs = stmt.getResultSet()) {
				Map<String, Integer> codeShares = new HashMap<>();
				while (rs.next()) {
					codeShares.put(rs.getString("cs_name"), rs.getInt("cs_site"));
				}
				codeShare.setCodeShares(codeShares);
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return codeShare;
	}

}
