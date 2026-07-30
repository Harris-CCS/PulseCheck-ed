package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteOptions;
import com.optum.pulsecheck.model.SiteSettings;

public class SiteDAO extends BaseDAO{
	
	public static Site findSiteByNumber(int siteId) {
		Site site = null;
		String sql =
			"SELECT "
				+ "rcopia.vendor_app as erx_vendor_app, rcopia.vendor_name as erx_vendor_name, rcopia.vendor_code as erx_vendor_password, "
				+ "(SELECT value FROM site_settings WHERE site = org.site AND [key] = 'erx_engine') AS erx_engine, "
				+ "org.* "
			+ "FROM "
				+ "org "
				+ "LEFT JOIN rcopia ON rcopia.site = org.site "
			+ "WHERE "
				+ " org.site = ?";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, siteId);
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					site = new Site(siteId,
							rs.getString("name"),
							rs.getString("status"),
							rs.getString("root").trim());
					site.setOptions(new SiteOptions(rs.getString("opts"), SiteSettingsDAO.getSiteSettings(siteId)));
					site.setSettings(new SiteSettings(rs.getInt("timeout")));
					site.setCodeShare(SiteCodeShareDAO.getAllCodeShares(siteId));

					// e-Rx settings
					try {
						site.setErxUrl(rs.getString("erx_url").trim());
						site.setErxUploadUrl(rs.getString("erx_url2").trim());
						site.setErxEngineUrl(rs.getString("erx_url3").trim());
						site.setErxUIUrl(rs.getString("erx_ui_url").trim());
						site.setErxApplicationName(rs.getString("erx_vendor_app").trim());
						site.setErxApiVersion(rs.getString("erx_engine").trim());
						site.setErxPracticeName(rs.getString("erx_practicename").trim());
						site.setErxPracticeUsername(rs.getString("erx_practiceusername").trim());
						site.setErxVendorName(rs.getString("erx_vendor_name").trim());
						site.setErxVendorPassword(rs.getString("erx_vendor_password").trim());
						site.setErxStation(rs.getString("erx_station").trim());
					} catch (Exception e) {
						e.printStackTrace();
					}
				}
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
        } catch (DAOException e) {
            e.printStackTrace();
        }
		return site;
	}
	
}
