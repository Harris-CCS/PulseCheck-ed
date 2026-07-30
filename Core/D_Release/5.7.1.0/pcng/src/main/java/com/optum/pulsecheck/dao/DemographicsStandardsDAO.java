package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.DemographicsStandards;
import com.optum.pulsecheck.model.Demographics;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;

public class DemographicsStandardsDAO extends BaseDAO {

	public static List<DemographicsStandards> getDemographicsStandardsByType(String type, int siteId) throws DAOException {
		String sql = "SELECT ds.id,ds.type,ds.code,ds.description,ds.altcode,ds.site,ds.status,idx.name AS demo_description FROM demographics_standards ds ";
		sql += "LEFT JOIN demographics_admin_map dam ON ds.type=dam.type AND ds.code=dam.standard_code AND ds.site=dam.site ";
		sql += "LEFT JOIN idx ON dam.code=idx.id AND dam.type=idx.type AND dam.site=idx.site ";
		sql += "WHERE ds.type=? AND ds.site=? ORDER BY LOWER(ds.description),LOWER(idx.name)";
		List<DemographicsStandards> demos = new ArrayList<>();
		List<DemographicsStandards> newdemos = new ArrayList<>();
		Site site = SiteDAO.findSiteByNumber(siteId);
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, type);
			SiteCodeShare.CodeShares codeShare = null;
			if (type.equals(Demographics.RACE)) {
				codeShare = SiteCodeShare.CodeShares.RACE;
			}
			stmt.setInt(++count, site.getCodeShare().getCodeShareSiteId(codeShare));
			ResultSet rs = stmt.executeQuery();
			while(rs.next()) {
				demos.add(createDemographicsStandardsFromResultSet(rs));
			}

			// the following code is dependent on the order of the sql results from above (by description)
			int size = demos.size();
			count = 0;
			int changeFlag = 0; // instead of implementing an overriding equals method
            String code = null;
            List<String> descriptions = new ArrayList<>();
			DemographicsStandards tempdemo = null;
            for (DemographicsStandards demo : demos) {
				++count;
				String currentCode = demo.getCode();
				if (currentCode.equals(code)) {
					descriptions.add(demo.getDemoDescription());
					changeFlag = 0;
				} else {
					if (code != null) {
						tempdemo.setDemoDescriptions(descriptions.toArray(new String[0]));
						newdemos.add(tempdemo);
					}
					descriptions.clear();
					descriptions.add(demo.getDemoDescription());
					code = currentCode;
					tempdemo = demo;
					changeFlag = 1;
				}	
				if (count == size) {
					if (changeFlag == 1) {
						demo.setDemoDescriptions(descriptions.toArray(new String[0]));
						newdemos.add(demo);
					}
					else {
						tempdemo.setDemoDescriptions(descriptions.toArray(new String[0]));
						newdemos.add(tempdemo);						
					}
				}
			}

			return newdemos;
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

	public static DemographicsStandards getDemographicsStandardsByCode(String type, String code, int siteId) throws DAOException {
		String sql = "SELECT * FROM demographics_standards WHERE type=? AND code=? AND site=?";
		Site site = SiteDAO.findSiteByNumber(siteId);
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, type);
			stmt.setString(++count, code);
			SiteCodeShare.CodeShares codeShare = null;
			if (type.equals(Demographics.RACE)) {
				codeShare = SiteCodeShare.CodeShares.RACE;
			}
			stmt.setInt(++count, site.getCodeShare().getCodeShareSiteId(codeShare));
            ResultSet rs = stmt.executeQuery();
            if (rs.next()) {
                DemographicsStandards demographic = createDemographicsStandardsFromResultSet(rs);
                rs.close();
                return demographic;
            } else {
                rs.close();
                return null;
            }
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
	
	public static void updateDemographicsStandards(DemographicsStandards demographics) throws DAOException {
		String sql = "UPDATE demographics_standards SET description=?, altcode=?, status=? WHERE type=? AND code=? AND site=?";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, demographics.getDescription());
			stmt.setString(++count, demographics.getAltCode());
			stmt.setString(++count, demographics.getStatus());
			stmt.setString(++count, demographics.getType());
			stmt.setString(++count, demographics.getCode());
			stmt.setInt(++count, demographics.getSite());
			stmt.executeUpdate();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
	
	public static void createDemographicsStandards(DemographicsStandards demographics) throws DAOException {
		String sql = "INSERT INTO demographics_standards (site, code, description, type, altcode) VALUES (?,?,?,?,?)";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setInt(++count, demographics.getSite());
			stmt.setString(++count, demographics.getCode());
			stmt.setString(++count, demographics.getDescription());
			stmt.setString(++count, demographics.getType());
			stmt.setString(++count, demographics.getAltCode());
			// status has a default of 'A'
			stmt.executeUpdate();
			conn.close();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

    private static DemographicsStandards createDemographicsStandardsFromResultSet(ResultSet rs) {
        DemographicsStandards demos = new DemographicsStandards();

        try {
            demos.setType(rs.getString("type"));
			demos.setSite(rs.getInt("site"));
            demos.setCode(rs.getString("code"));
            demos.setDescription(rs.getString("description"));
            demos.setAltCode(rs.getString("altcode"));
            demos.setStatus(rs.getString("status"));
            demos.setDemoDescription(rs.getString("demo_description"));
        }
        catch (SQLException e) {
            e.printStackTrace();
        }

        return demos;
    }

}
