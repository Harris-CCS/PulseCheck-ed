package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.MedicationIndication;

public class MedicationIndicationDAO extends BaseDAO {

	private static MedicationIndication populateMedicationIndicationFromResultSet(ResultSet rs, MedicationIndication.History lookup) throws SQLException {
		MedicationIndication medIndication = new MedicationIndication();
		medIndication.setId(rs.getInt("id"));
		medIndication.setSite(rs.getInt("site"));
		medIndication.setCode(rs.getString("code"));
		medIndication.setDescription(rs.getString("description"));
		medIndication.setStatus(rs.getString("status"));
		medIndication.setPosition(rs.getInt("position"));

		if (lookup == MedicationIndication.History.SUMMARY || lookup == MedicationIndication.History.MODIFIED) {
			medIndication.setModifiedDate(rs.getString("modified_date"));
			medIndication.setModifiedUser(UserDAO.getUserById(rs.getInt("modified_user")));
		}
		if (lookup == MedicationIndication.History.SUMMARY || lookup == MedicationIndication.History.FULL) {
			String sql = "SELECT ";
			if (lookup == MedicationIndication.History.SUMMARY) {
				sql += "TOP 1 ";
			}
			sql += "* FROM medication_indication_history WHERE status_id=? ORDER BY modified_date";
			List<MedicationIndication> history = new ArrayList<>();
			try (Connection conn = getConnection();
					PreparedStatement stmt = conn.prepareStatement(sql);){
				stmt.setInt(1, medIndication.getId());
				try (ResultSet rs1 = stmt.executeQuery()) {
					while (rs1.next()) {
						if (lookup == MedicationIndication.History.SUMMARY) { 
							medIndication.setCreatedDate(rs1.getString("modified_date"));
							medIndication.setCreatedUser(UserDAO.getUserById(rs1.getInt("modified_user")));
						}
						else {
							MedicationIndication oldMedIndication = populateMedicationIndicationFromResultSet(rs1, MedicationIndication.History.MODIFIED);
							oldMedIndication.setId(medIndication.getId());
							history.add(oldMedIndication);
						}
					}
				}
			}
			catch (SQLException e) {
				e.printStackTrace();
			}
			if (!history.isEmpty()) {
				medIndication.setHistory(history);
			}
		}
		return medIndication;
	}
	
	public static List<MedicationIndication> getMedIndication(int siteId, MedicationIndication.History lookup, boolean inactives) {
		String sql = "SELECT * FROM medication_indication WHERE site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		List<MedicationIndication> medIndication = new ArrayList<>();
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, siteId);
			if (!inactives) {
				stmt.setString(2, MedicationIndication.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				while (rs.next()) {
					medIndication.add(populateMedicationIndicationFromResultSet(rs, lookup));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return medIndication;
	}

	public static MedicationIndication getMedIndicationById(int id, int siteId, MedicationIndication.History lookup, boolean inactives) {
		String sql = "SELECT * FROM medication_indication WHERE id=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setInt(++count, id);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, MedicationIndication.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateMedicationIndicationFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}

	public static MedicationIndication getMedIndicationByCode(String code, int siteId, MedicationIndication.History lookup, boolean inactives) {
		String sql = "SELECT * FROM medication_indication WHERE code=? AND site=?";
		if (!inactives) {
			sql += " AND status=?";
		}
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, code);
			stmt.setInt(++count, siteId);
			if (!inactives) {
				stmt.setString(++count, MedicationIndication.STATUS_ACTIVE);
			}
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateMedicationIndicationFromResultSet(rs, lookup);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}
	
	public static void updateMedIndication(MedicationIndication medIndication) throws DAOException {
		String sql = "UPDATE medication_indication SET description=?, status=?, position=?, modified_user=?, modified_date=DEFAULT WHERE id=?";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, medIndication.getDescription());
			stmt.setString(++count, medIndication.getStatus());
			stmt.setInt(++count, medIndication.getPosition());
			stmt.setInt(++count, medIndication.getModifiedUser().getId());
			stmt.setInt(++count, medIndication.getId());
			stmt.executeUpdate();
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
	
	public static void createMedIndication(MedicationIndication medIndication) throws DAOException {
		String sql = "INSERT INTO medication_indication (site, code, description, status, position, modified_user) VALUES (?,?,?,?,?,?)";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
			int count = 0;
			stmt.setInt(++count, medIndication.getSite());
			stmt.setString(++count, medIndication.getCode());
			stmt.setString(++count, medIndication.getDescription());
			stmt.setString(++count, medIndication.getStatus());
			stmt.setInt(++count, medIndication.getPosition());
			stmt.setInt(++count, medIndication.getModifiedUser().getId());
			stmt.executeUpdate();
			try (ResultSet rs = stmt.getGeneratedKeys()) {
				if (rs.next()) {
					medIndication.setId(rs.getInt(1));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}
}
