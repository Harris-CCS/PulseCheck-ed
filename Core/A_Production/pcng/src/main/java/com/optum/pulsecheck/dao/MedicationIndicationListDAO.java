package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.MedicationIndicationList;

public class MedicationIndicationListDAO extends BaseDAO {

	private static MedicationIndicationList populateMedicationIndicationListFromResultSet(ResultSet rs) throws SQLException {
		MedicationIndicationList medIndicationList = new MedicationIndicationList();
		medIndicationList.setId(rs.getInt("id"));
		medIndicationList.setSite(rs.getInt("site"));
		medIndicationList.setSubCat(rs.getInt("sub_cat"));
		medIndicationList.setModifiedDate(rs.getString("modified_date"));
		medIndicationList.setModifiedUser(UserDAO.getUserById(rs.getInt("modified_user")));

		return medIndicationList;
	}

	public static List<MedicationIndicationList> getMedIndicationList(int siteId) {
		String sql = "SELECT * FROM medication_indication_list WHERE site=?";
		List<MedicationIndicationList> medIndicationList = new ArrayList<>();
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, siteId);
			try (ResultSet rs = stmt.executeQuery();) {
				while (rs.next()) {
					medIndicationList.add(populateMedicationIndicationListFromResultSet(rs));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return medIndicationList;
	}

	public static MedicationIndicationList getMedIndicationListById(int id) {
		String sql = "SELECT * FROM medication_indication_list WHERE id=?";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setInt(++count, id);
			try (ResultSet rs = stmt.executeQuery();) {
				if (rs.next()) {
					return populateMedicationIndicationListFromResultSet(rs);
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
		}
		return null;
	}

	public static void createMedIndicationList(MedicationIndicationList medIndicationList) throws DAOException {
		String sql = "INSERT INTO medication_indication_list (site, sub_cat, modified_user) VALUES (?,?,?)";
		try (Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
			int count = 0;
			stmt.setInt(++count, medIndicationList.getSite());
			stmt.setInt(++count, medIndicationList.getSubCat());
			stmt.setInt(++count, medIndicationList.getModifiedUser().getId());
			stmt.executeUpdate();
			try (ResultSet rs = stmt.getGeneratedKeys()) {
				if (rs.next()) {
					medIndicationList.setId(rs.getInt(1));
				}
			}
		}
		catch (SQLException e) {
			e.printStackTrace();
			throw new DAOException(e.getMessage());
		}
	}

    public static MedicationIndicationList deleteMedIndicationList(MedicationIndicationList medIndicationList) throws DAOException {
        String sql = "DELETE FROM medication_indication_list WHERE id = ?";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
            statement.setInt(++counter, medIndicationList.getId());
            statement.executeUpdate();
            return medIndicationList;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

	public static void updateMedicationIndicationList(MedicationIndicationList medIndicationsList, int siteId) throws DAOException {
		createMedIndicationList(medIndicationsList);
	}
}
