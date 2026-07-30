package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.Demographics;
import com.optum.pulsecheck.model.DemographicsStandards;
import com.optum.pulsecheck.model.Race;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;

public class DemographicsDAO extends BaseDAO {

	public static List<Demographics> getDemographicsByType(String type, int siteId) throws DAOException {
		String sql = "SELECT rtrim(idx.type) AS type,idx.site,rtrim(idx.id) AS id,idx.status,rtrim(name) AS name,rtrim(misc) AS misc,ds.description,misc3 FROM idx ";
		sql += "LEFT JOIN demographics_admin_map dam ON idx.type=dam.type AND idx.id=dam.code AND idx.site=dam.site ";
		sql += "LEFT JOIN demographics_standards ds ON ds.type=dam.type AND ds.code=dam.standard_code AND ds.site=dam.site ";
		sql += "WHERE idx.type=? AND idx.site=? ORDER BY LOWER(name)";
		List<Demographics> demos = new ArrayList<>();
		Site site = SiteDAO.findSiteByNumber(siteId);
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, type);
			SiteCodeShare.CodeShares codeShareType = null;
			if (type.equals(Demographics.RACE)) {
				codeShareType = SiteCodeShare.CodeShares.RACE;
			}
			int codeShareSite = siteId;
			if (codeShareType != null) {
				codeShareSite = site.getCodeShare().getCodeShareSiteId(codeShareType);
			}
			stmt.setInt(++count, codeShareSite);
			ResultSet rs = stmt.executeQuery();
			while(rs.next()) {
				demos.add(createDemographicsFromResultSet(rs));
			}

			return demos;
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

	public static Demographics getDemographicsByCode(String type, String code, int siteId) throws DAOException {
		String sql = "SELECT rtrim(type) AS type,site,rtrim(id) AS id,status,rtrim(name) AS name,rtrim(misc) AS misc FROM idx WHERE type=? AND id=? AND site=?";
		Site site = SiteDAO.findSiteByNumber(siteId);
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, type);
			stmt.setString(++count, code);
			SiteCodeShare.CodeShares codeShareType = null;
			if (type.equals(Demographics.RACE)) {
				codeShareType = SiteCodeShare.CodeShares.RACE;
			}
			int codeShareSite = siteId;
			if (codeShareType != null) {
				codeShareSite = site.getCodeShare().getCodeShareSiteId(codeShareType);
			}
			stmt.setInt(++count, codeShareSite);
            ResultSet rs = stmt.executeQuery();
            if (rs.next()) {
                Demographics demographic = createDemographicsFromResultSet(rs);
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

	public static List<Demographics> searchDemographicsByText(String type, String text, int siteId) throws DAOException {
		String sql = "SELECT rtrim(type) AS type,site,rtrim(id) AS id,status,rtrim(name) AS name,rtrim(misc) AS misc FROM idx WHERE type=? AND name like ? + '%' AND site=?";
		Site site = SiteDAO.findSiteByNumber(siteId);
		List<Demographics> demos = new ArrayList<>();
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, type);
			stmt.setString(++count, text);
			SiteCodeShare.CodeShares codeShare = null;
			if (type.equals(Demographics.RACE)) {
				codeShare = SiteCodeShare.CodeShares.RACE;
			}
			stmt.setInt(++count, site.getCodeShare().getCodeShareSiteId(codeShare));
            ResultSet rs = stmt.executeQuery();
            while(rs.next()) {
				demos.add(createDemographicsFromResultSet(rs));
			}
			return demos;
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

	public static List<Race> searchRaceByText(String text, int siteId) throws DAOException {
		String sql = "SELECT top 50 idx.site,rtrim(idx.id) AS id,idx.status,rtrim(name) AS name,rtrim(misc) AS misc, ds.description AS omb, 1 AS orderby " +
					 "FROM idx " +
					 "LEFT JOIN demographics_admin_map dam ON dam.site=idx.site AND dam.type=idx.type AND dam.code=idx.id " +
					 "LEFT JOIN demographics_standards ds ON ds.type=dam.type AND ds.code=dam.standard_code AND ds.site=dam.site AND ds.status=? " +
					 "WHERE idx.type=? AND idx.name like ? + '%' AND idx.site=? AND idx.status=? " +
					 "UNION " +
					 "SELECT top 50 idx.site,rtrim(idx.id) AS id,idx.status,rtrim(name) AS name,rtrim(misc) AS misc, ds.description AS omb, 2 AS orderby " +
					 "FROM idx " +
					 "LEFT JOIN demographics_admin_map dam ON dam.site=idx.site AND dam.type=idx.type AND dam.code=idx.id " +
					 "LEFT JOIN demographics_standards ds ON ds.type=dam.type AND ds.code=dam.standard_code AND ds.site=dam.site AND ds.status=? " +
					 "WHERE idx.type=? AND ds.description like ? + '%' AND idx.site=? AND idx.status=? " +					 
					 "ORDER BY orderby,name";
		Site site = SiteDAO.findSiteByNumber(siteId);
		List<Race> races = new ArrayList<>();
		try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, DemographicsStandards.STATUS_ACTIVE);
			stmt.setString(++count, Demographics.RACE);
			stmt.setString(++count, text);
			SiteCodeShare.CodeShares codeShare = null;
			codeShare = SiteCodeShare.CodeShares.RACE;
			stmt.setInt(++count, site.getCodeShare().getCodeShareSiteId(codeShare));
            stmt.setString(++count, Demographics.STATUS_ACTIVE);
			// UNION
			stmt.setString(++count, DemographicsStandards.STATUS_ACTIVE);
			stmt.setString(++count, Demographics.RACE);
			stmt.setString(++count, text);
			stmt.setInt(++count, site.getCodeShare().getCodeShareSiteId(codeShare));
            stmt.setString(++count, Demographics.STATUS_ACTIVE);
            ResultSet rs = stmt.executeQuery();
            while(rs.next()) {
				races.add(createRaceFromResultSet(rs));
			}
			return races;
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

	public static void updateDemographics(Demographics demographics) throws DAOException {
		String sql = "UPDATE idx SET name=?, status=?, misc=?, misc3=? WHERE type=? AND id=? AND site=?";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			conn.setAutoCommit(false);
			int count = 0;
			stmt.setString(++count, demographics.getDescription());
			stmt.setString(++count, demographics.getStatus());
			if ( demographics.getAlternateCode() != null && !demographics.getAlternateCode().equals("") ) {
				stmt.setString(++count, demographics.getAlternateCode());
			}
			else {
				stmt.setString(++count, null);
			}
			if (demographics.getType().equals(Demographics.RACE)) {
				stmt.setString(++count, null);
			}
			else {
				stmt.setString(++count, Integer.toString(demographics.getPosition()));
			}
			stmt.setString(++count, demographics.getType());
			stmt.setString(++count, demographics.getCode());
			stmt.setInt(++count, demographics.getSite());
			stmt.executeUpdate();
			if ( demographics.getType().equals(Demographics.RACE) ) {
				deleteDemoAdminMap(demographics, conn);
				if (demographics.getStandardCode() != null) {
					addDemoAdminMap(demographics, conn);
				}
			}
			conn.commit();
			conn.setAutoCommit(true);
			conn.close();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

	public static void createDemographics(Demographics demographics) throws DAOException {
		String sql = "INSERT INTO idx (site, id, name, status, type, misc, misc3) VALUES (?,?,?,?,?,?,?)";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			conn.setAutoCommit(false);
			int count = 0;
			stmt.setInt(++count, demographics.getSite());
			stmt.setString(++count, demographics.getCode());
			stmt.setString(++count, demographics.getDescription());
			stmt.setString(++count, demographics.getStatus());
			stmt.setString(++count, demographics.getType());
			if ( demographics.getAlternateCode() != null && !demographics.getAlternateCode().equals("") ) {
				stmt.setString(++count, demographics.getAlternateCode());
			}
			else {
				stmt.setString(++count, null);
			}
			if (demographics.getType().equals(Demographics.RACE)) {
				stmt.setString(++count, null);
			}
			else {
				stmt.setString(++count, Integer.toString(demographics.getPosition()));
			}
			stmt.executeUpdate();
			if ( demographics.getType().equals(Demographics.RACE) ) {
				if (demographics.getStandardCode() != null) {
					addDemoAdminMap(demographics, conn);
				}
			}
			conn.commit();
			conn.setAutoCommit(true);
			conn.close();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

    private static Demographics createDemographicsFromResultSet(ResultSet rs) {
        Demographics demos = new Demographics();

        try {
            demos.setType(rs.getString("type"));
			demos.setSite(rs.getInt("site"));
			demos.setId(rs.getString("id"));
            demos.setCode(rs.getString("id"));
			demos.setStatus(rs.getString("status"));
            demos.setDescription(rs.getString("name"));
			if (rs.getString("misc") != null) {
              demos.setAlternateCode(rs.getString("misc"));
			}
            demos.setStandardDescription(rs.getString("description"));
            if (rs.getString("misc3") != null && !rs.getString("misc3").equals("")) {
			  demos.setPosition(Integer.parseInt(rs.getString("misc3")));
            }
        }
        catch (SQLException e) {
            e.printStackTrace();
        }

        return demos;
    }

    private static Race createRaceFromResultSet(ResultSet rs) {
        Race race = new Race();

        try {
			race.setSite(rs.getInt("site"));
            race.setCode(rs.getString("id"));
			race.setStatus(rs.getString("status"));
            race.setDescription(rs.getString("name"));
            race.setOMB(rs.getString("omb"));
        }
        catch (SQLException e) {
            e.printStackTrace();
        }

        return race;
    }

    public static int getCountOfCodeSet(String type, int siteId) throws DAOException{
        String sql = "SELECT count(*) AS count FROM idx WHERE type=? AND site=? AND status=?";
        Site site = SiteDAO.findSiteByNumber(siteId);

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
			statement.setString(++counter, type);
			SiteCodeShare.CodeShares codeShareType = null;
			/* Currently just for race */
			if (type.equals(Demographics.RACE)) {
				codeShareType = SiteCodeShare.CodeShares.RACE;
			}
			int codeShareSiteId = siteId;
			if (codeShareType != null) {
				codeShareSiteId = site.getCodeShare().getCodeShareSiteId(codeShareType);
			}
			statement.setInt(++counter, codeShareSiteId);
            statement.setString(++counter, Demographics.STATUS_ACTIVE);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return rs.getInt("count");
            }

            throw new DAOException("Could not determine count of idx table");

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

	public static void addDemoAdminMap(Demographics demographics, Connection conn) throws SQLException {
		String sql = "INSERT INTO demographics_admin_map (type, code, standard_code, site)"
				   + " VALUES (?, ?, ?, ?)";
		try (PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, demographics.getType());
			stmt.setString(++count, demographics.getCode());
			stmt.setString(++count, demographics.getStandardCode());
			stmt.setInt(++count, demographics.getSite());
			stmt.executeUpdate();
		}
	}

	public static void deleteDemoAdminMap(Demographics demographics, Connection conn) throws SQLException {
		String sql = "DELETE FROM demographics_admin_map WHERE type = ? AND code = ? AND site = ?";
		try (PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, demographics.getType());
			stmt.setString(++count, demographics.getCode());
			stmt.setInt(++count, demographics.getSite());
			stmt.executeUpdate();
		}
	}
}
