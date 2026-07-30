package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.DurationOverride;

public class DurationOverrideDAO extends BaseDAO {

	private static DurationOverride populateDurationOverrideFromResultSet(ResultSet rs, DurationOverride.History lookup) throws SQLException {
		DurationOverride durOverride = new DurationOverride();
		durOverride.setId(rs.getInt("id"));
		durOverride.setSite(rs.getInt("site"));
		durOverride.setCode(rs.getString("code"));
		durOverride.setDescription(rs.getString("description"));
		durOverride.setStatus(rs.getString("status"));
		durOverride.setPosition(rs.getInt("position"));

		if (lookup == DurationOverride.History.SUMMARY || lookup == DurationOverride.History.MODIFIED) {
			durOverride.setModifiedDate(rs.getString("modified_date"));
			durOverride.setModifiedUser(UserDAO.getUserById(rs.getInt("modified_user")));
		}
		if (lookup == DurationOverride.History.SUMMARY || lookup == DurationOverride.History.FULL) {
			String sql = "SELECT ";
			if (lookup == DurationOverride.History.SUMMARY) {
				sql += "TOP 1 ";
			}
			sql += "* FROM duration_override_history WHERE status_id=? ORDER BY modified_date";
			List<DurationOverride> history = new ArrayList<>();
			try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);){
				stmt.setInt(1, durOverride.getId());
				try (ResultSet rs1 = stmt.executeQuery()) {
					while (rs1.next()) {
						if (lookup == DurationOverride.History.SUMMARY) { 
							durOverride.setCreatedDate(rs1.getString("modified_date"));
							durOverride.setCreatedUser(UserDAO.getUserById(rs1.getInt("modified_user")));
						}
						else {
							DurationOverride oldDurOverride = populateDurationOverrideFromResultSet(rs1, DurationOverride.History.MODIFIED);
							oldDurOverride.setId(durOverride.getId());
							history.add(oldDurOverride);
						}
					}
				}
			}
			catch (SQLException e) {
				e.printStackTrace();
			}
			if (!history.isEmpty()) {
				durOverride.setHistory(history);
			}
		}
		return durOverride;
	}
	
	public static List<DurationOverride> getDurOverride(int siteId, DurationOverride.History lookup, boolean inactives) {
		String sql = "SELECT * FROM duration_override WHERE site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		List<DurationOverride> durOverride = new ArrayList<>();
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, siteId);
			if (!inactives) {
				stmt.setString(2, DurationOverride.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				while (rs.next()) {
					durOverride.add(populateDurationOverrideFromResultSet(rs, lookup));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return durOverride;
	}

	public static DurationOverride getDurOverrideById(int id, int siteId, DurationOverride.History lookup, boolean inactives) {
		String sql = "SELECT * FROM duration_override WHERE id=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setInt(++count, id);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, DurationOverride.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateDurationOverrideFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}

	public static DurationOverride getDurOverrideByCode(String code, int siteId, DurationOverride.History lookup, boolean inactives) {
		String sql = "SELECT * FROM duration_override WHERE code=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, code);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, DurationOverride.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateDurationOverrideFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}
	
	public static void updateDurOverride(DurationOverride durOverride) throws DAOException {
		String sql = "UPDATE duration_override SET description=?, status=?, position=?, modified_user=?, modified_date=DEFAULT WHERE id=?";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, durOverride.getDescription());
			stmt.setString(++count, durOverride.getStatus());
			stmt.setInt(++count, durOverride.getPosition());
			stmt.setInt(++count, durOverride.getModifiedUser().getId());
			stmt.setInt(++count, durOverride.getId());
			stmt.executeUpdate();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
	
	public static void createDurOverride(DurationOverride durOverride) throws DAOException {
		String sql = "INSERT INTO duration_override (site, code, description, status, position, modified_user) VALUES (?,?,?,?,?,?)";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
			int count = 0;
			stmt.setInt(++count, durOverride.getSite());
			stmt.setString(++count, durOverride.getCode());
			stmt.setString(++count, durOverride.getDescription());
			stmt.setString(++count, durOverride.getStatus());
			stmt.setInt(++count, durOverride.getPosition());
			stmt.setInt(++count, durOverride.getModifiedUser().getId());
			stmt.executeUpdate();
			try (ResultSet rs = stmt.getGeneratedKeys()) {
				if (rs.next()) {
					durOverride.setId(rs.getInt(1));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
}
