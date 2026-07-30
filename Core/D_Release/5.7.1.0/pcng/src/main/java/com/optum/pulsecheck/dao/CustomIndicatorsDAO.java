package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.CustomIndicators;

public class CustomIndicatorsDAO extends BaseDAO {

	private static CustomIndicators populateCustomIndicatorsFromResultSet(ResultSet rs, CustomIndicators.History lookup) throws SQLException {
		CustomIndicators customIndicators = new CustomIndicators();
		customIndicators.setId(rs.getInt("id"));
		customIndicators.setSite(rs.getInt("site"));
		customIndicators.setCode(rs.getString("code"));
		customIndicators.setDescription(rs.getString("description"));
		customIndicators.setTemplate(rs.getString("template"));
		customIndicators.setStatus(rs.getString("status"));
		customIndicators.setPatientDisplay(rs.getString("patient_display"));
		customIndicators.setIndicatorDisplay(rs.getString("indicator_display"));
		customIndicators.setArchivePullthru(rs.getString("archive_pullthru"));

		if (lookup == CustomIndicators.History.SUMMARY || lookup == CustomIndicators.History.MODIFIED) {
			customIndicators.setModifiedDate(rs.getString("modified_date"));
			customIndicators.setModifiedUser(UserDAO.getUserById(rs.getInt("modified_user")));
		}
		if (lookup == CustomIndicators.History.SUMMARY || lookup == CustomIndicators.History.FULL) {
			String sql = "SELECT ";
			if (lookup == CustomIndicators.History.SUMMARY) {
				sql += "TOP 1 ";
			}
			sql += "* FROM custom_indicators_history WHERE status_id=? ORDER BY modified_date";
			List<CustomIndicators> history = new ArrayList<>();
			try (Connection conn = getConnection();
					PreparedStatement stmt = conn.prepareStatement(sql);){
				stmt.setInt(1, customIndicators.getId());
				try (ResultSet rs1 = stmt.executeQuery()) {
					while (rs1.next()) {
						if (lookup == CustomIndicators.History.SUMMARY) { 
							customIndicators.setCreatedDate(rs1.getString("modified_date"));
							customIndicators.setCreatedUser(UserDAO.getUserById(rs1.getInt("modified_user")));
						}
						else {
							CustomIndicators oldCustomIndicators = populateCustomIndicatorsFromResultSet(rs1, CustomIndicators.History.MODIFIED);
							oldCustomIndicators.setId(customIndicators.getId());
							history.add(oldCustomIndicators);
						}
					}
				}
			}
			catch (SQLException e) {
				e.printStackTrace();
			}
			if (!history.isEmpty()) {
				customIndicators.setHistory(history);
			}
		}
		return customIndicators;
	}
	
	public static List<CustomIndicators> getCustomIndicators(int siteId, CustomIndicators.History lookup, boolean inactives) {
		String sql = "SELECT * FROM custom_indicators WHERE site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		List<CustomIndicators> customIndicators = new ArrayList<>();
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, siteId);
			if (!inactives) {
				stmt.setString(2, CustomIndicators.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				while (rs.next()) {
					customIndicators.add(populateCustomIndicatorsFromResultSet(rs, lookup));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return customIndicators;
	}

	public static CustomIndicators getCustomIndicatorsById(int id, int siteId, CustomIndicators.History lookup, boolean inactives) {
		String sql = "SELECT * FROM custom_indicators WHERE id=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setInt(++count, id);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, CustomIndicators.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateCustomIndicatorsFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}

	public static CustomIndicators getCustomIndicatorsByCode(String code, int siteId, CustomIndicators.History lookup, boolean inactives) {
		String sql = "SELECT * FROM custom_indicators WHERE code=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, code);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, CustomIndicators.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateCustomIndicatorsFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}
	
	private static int getActiveIndicatorsCount(int siteId) {
		String sql = "SELECT count(code) as total FROM custom_indicators WHERE site=? AND status='A'";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
				int count = 0;
				stmt.setInt(++count, siteId);
				ResultSet rs = stmt.executeQuery();
				if (rs.next()) {
					return rs.getInt("total");
				} else {
					return -1;
				}
		}
		catch (SQLException e) {
			e.printStackTrace();
			return -1;
		}
	}
	
	/* public static List<activeSites> getActiveSites() {
		String sql = "SELECT name FROM org WHERE status=?";
		
		List<activeSites> activeSites = new ArrayList<>();
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, STATUS_ACTIVE);
			
			try (ResultSet rs = stmt.executeQuery();) {
				while (rs.next()) {
					activeSites.add(rs.getString("name"));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return activeSites;
	} */
	
	public static void updateCustomIndicators(CustomIndicators customIndicators) throws DAOException {
		String sql = "UPDATE custom_indicators SET description=?, template=?, status=?, patient_display=?, indicator_display=?, archive_pullthru=?, modified_user=?, modified_date=DEFAULT WHERE id=?";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, customIndicators.getDescription());
			stmt.setString(++count, customIndicators.getTemplate());
			stmt.setString(++count, customIndicators.getStatus());
			stmt.setString(++count, customIndicators.getPatientDisplay());
			stmt.setString(++count, customIndicators.getIndicatorDisplay());
			stmt.setString(++count, customIndicators.getArchivePullthru());
			stmt.setInt(++count, customIndicators.getModifiedUser().getId());
			stmt.setInt(++count, customIndicators.getId());
			stmt.executeUpdate();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
	
	public static void createCustomIndicators(CustomIndicators customIndicators) throws DAOException {
		int rowcount = getActiveIndicatorsCount(customIndicators.getSite());
		String sql = "INSERT INTO custom_indicators (site, code, description, template, status, patient_display, indicator_display, archive_pullthru, modified_user) VALUES (?,?,?,?,?,?,?,?,?)";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
			int count = 0;
			stmt.setInt(++count, customIndicators.getSite());
			stmt.setString(++count, customIndicators.getCode());
			stmt.setString(++count, customIndicators.getDescription());
			stmt.setString(++count, customIndicators.getTemplate());
			stmt.setString(++count, rowcount > 20 ? CustomIndicators.STATUS_INACTIVE : customIndicators.getStatus());
			stmt.setString(++count, customIndicators.getPatientDisplay());
			stmt.setString(++count, customIndicators.getIndicatorDisplay());
			stmt.setString(++count, customIndicators.getArchivePullthru());
			stmt.setInt(++count, customIndicators.getModifiedUser().getId());
			stmt.executeUpdate();
			try (ResultSet rs = stmt.getGeneratedKeys()) {
				if (rs.next()) {
					customIndicators.setId(rs.getInt(1));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
}
