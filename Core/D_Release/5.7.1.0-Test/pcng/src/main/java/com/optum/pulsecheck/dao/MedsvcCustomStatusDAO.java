package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.MedsvcCustomStatus;

public class MedsvcCustomStatusDAO extends BaseDAO {

	private static MedsvcCustomStatus populateCustomStatusFromResultSet(ResultSet rs, MedsvcCustomStatus.History lookup) throws SQLException {
		MedsvcCustomStatus customStatus = new MedsvcCustomStatus();
		customStatus.setId(rs.getInt("id"));
		customStatus.setSite(rs.getInt("site"));
		customStatus.setCode(rs.getString("code"));
		customStatus.setDescription(rs.getString("description"));
		customStatus.setVerbiage(rs.getString("verbiage"));
		customStatus.setTemplate(rs.getString("template"));
		customStatus.setStatus(rs.getString("status"));
		customStatus.setColor(rs.getString("color").trim());
		customStatus.setDisplay(rs.getString("display"));
		customStatus.setPlace(rs.getString("place"));
		customStatus.setPosition(rs.getInt("position"));

		if (lookup == MedsvcCustomStatus.History.SUMMARY || lookup == MedsvcCustomStatus.History.MODIFIED) {
			customStatus.setModifiedDate(rs.getString("modified_date"));
			customStatus.setModifiedUser(UserDAO.getUserById(rs.getInt("modified_user")));
		}
		if (lookup == MedsvcCustomStatus.History.SUMMARY || lookup == MedsvcCustomStatus.History.FULL) {
			String sql = "SELECT ";
			if (lookup == MedsvcCustomStatus.History.SUMMARY) {
				sql += "TOP 1 ";
			}
			sql += "* FROM medsvc_custom_statuses_history WHERE status_id=? ORDER BY modified_date";
			List<MedsvcCustomStatus> history = new ArrayList<>();
			try (Connection conn = getConnection();
					PreparedStatement stmt = conn.prepareStatement(sql);){
				stmt.setInt(1, customStatus.getId());
				try (ResultSet rs1 = stmt.executeQuery()) {
					while (rs1.next()) {
						if (lookup == MedsvcCustomStatus.History.SUMMARY) { 
							customStatus.setCreatedDate(rs1.getString("modified_date"));
							customStatus.setCreatedUser(UserDAO.getUserById(rs1.getInt("modified_user")));
						}
						else {
							MedsvcCustomStatus oldCustomStatus = populateCustomStatusFromResultSet(rs1, MedsvcCustomStatus.History.MODIFIED);
							oldCustomStatus.setId(customStatus.getId());
							history.add(oldCustomStatus);
						}
					}
				}
			}
			catch (SQLException e) {
				e.printStackTrace();
			}
			if (!history.isEmpty()) {
				customStatus.setHistory(history);
			}
		}
		return customStatus;
	}
	
	public static List<MedsvcCustomStatus> getCustomStatuses(int siteId, MedsvcCustomStatus.History lookup, boolean inactives) {
		String sql = "SELECT * FROM medsvc_custom_statuses WHERE site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		List<MedsvcCustomStatus> customStatuses = new ArrayList<>();
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, siteId);
			if (!inactives) {
				stmt.setString(2, MedsvcCustomStatus.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				while (rs.next()) {
					customStatuses.add(populateCustomStatusFromResultSet(rs, lookup));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return customStatuses;
	}

	public static MedsvcCustomStatus getCustomStatusById(int id, int siteId, MedsvcCustomStatus.History lookup, boolean inactives) {
		String sql = "SELECT * FROM medsvc_custom_statuses WHERE id=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setInt(++count, id);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, MedsvcCustomStatus.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateCustomStatusFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}

	public static MedsvcCustomStatus getCustomStatusByCode(String code, int siteId, MedsvcCustomStatus.History lookup, boolean inactives) {
		String sql = "SELECT * FROM medsvc_custom_statuses WHERE code=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, code);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, MedsvcCustomStatus.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateCustomStatusFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}
	
	public static void updateCustomStatus(MedsvcCustomStatus customStatus) throws DAOException {
		String sql = "UPDATE medsvc_custom_statuses SET description=?, verbiage=?, template=?, status=?, color=?, display=?, place=?, position=?, modified_user=?, modified_date=DEFAULT WHERE id=?";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, customStatus.getDescription());
			stmt.setString(++count, customStatus.getVerbiage());
			stmt.setString(++count, customStatus.getTemplate());
			stmt.setString(++count, customStatus.getStatus());
			stmt.setString(++count, customStatus.getColor());
			stmt.setString(++count, customStatus.getDisplay());
			stmt.setString(++count, customStatus.getPlace());
			stmt.setInt(++count, customStatus.getPosition());
			stmt.setInt(++count, customStatus.getModifiedUser().getId());
			stmt.setInt(++count, customStatus.getId());
			stmt.executeUpdate();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
	
	public static void createCustomStatus(MedsvcCustomStatus customStatus) throws DAOException {
		String sql = "INSERT INTO medsvc_custom_statuses (site, code, description, verbiage, template, status, color, display, place, position, modified_user) VALUES (?,?,?,?,?,?,?,?,?,?,?)";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
			int count = 0;
			stmt.setInt(++count, customStatus.getSite());
			stmt.setString(++count, customStatus.getCode());
			stmt.setString(++count, customStatus.getDescription());
			stmt.setString(++count, customStatus.getVerbiage());
			stmt.setString(++count, customStatus.getTemplate());
			stmt.setString(++count, customStatus.getStatus());
			stmt.setString(++count, customStatus.getColor());
			stmt.setString(++count, customStatus.getDisplay());
			stmt.setString(++count, customStatus.getPlace());
			stmt.setInt(++count, customStatus.getPosition());
			stmt.setInt(++count, customStatus.getModifiedUser().getId());
			stmt.executeUpdate();
			try (ResultSet rs = stmt.getGeneratedKeys()) {
				if (rs.next()) {
					customStatus.setId(rs.getInt(1));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
}
