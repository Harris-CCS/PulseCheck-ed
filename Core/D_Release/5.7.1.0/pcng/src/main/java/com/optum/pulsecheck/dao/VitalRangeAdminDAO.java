package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.VitalRangeAdmin;
import org.omg.CORBA.BAD_CONTEXT;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 3/25/15.
 */
public class VitalRangeAdminDAO extends BaseDAO {

    public static List<VitalRangeAdmin> getChangeHistoryForSite(int site) throws DAOException {
        String sql = "SELECT * FROM vital_ranges_admin WHERE site = ? ORDER BY changeDate DESC";

        try (Connection connection = getConnection();
        PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
            statement.setInt(++counter, site);

            ResultSet rs = statement.executeQuery();

            List<VitalRangeAdmin> changeHistory = new ArrayList<>();

            while(rs.next()) {
                changeHistory.add(createFromResultSet(rs));
            }

            rs.close();

            return changeHistory;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    public static VitalRangeAdmin getLatestChangeRecordForSite(int site) throws DAOException {
        String sql = "SELECT top(1) * FROM vital_ranges_admin WHERE site = ? ORDER BY changeDate DESC";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
            statement.setInt(++counter, site);

            ResultSet rs = statement.executeQuery();

            VitalRangeAdmin vitalRangeAdmin = new VitalRangeAdmin();
            if (rs.next()) {
                vitalRangeAdmin = createFromResultSet(rs);
            }

            rs.close();

            return vitalRangeAdmin;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }


    public static VitalRangeAdmin createChangeRecord(User user, int site, String changedData) throws DAOException {
        String sql = "INSERT INTO vital_ranges_admin" +
                " (username, userId, changeDate, site, changedData)" +
                " VALUES(?, ?, SYSDATETIMEOFFSET(), ?, ?)";

        VitalRangeAdmin changeRecord = new VitalRangeAdmin();

        changeRecord.setUserId(user.getId());
        changeRecord.setUsername(user.getFirstName() + " " + user.getLastName());
        changeRecord.setChangedData(changedData);
        changeRecord.setSite(site);

        try (Connection connection = getConnection();
        PreparedStatement statement = connection.prepareStatement(sql);) {

             int counter = 0;

            statement.setString(++counter, changeRecord.getUsername());
            statement.setInt(++counter, changeRecord.getUserId());
            statement.setInt(++counter, changeRecord.getSite());
            statement.setString(++counter, changeRecord.getChangedData());

            statement.execute();

            return changeRecord;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }


    }


    private static VitalRangeAdmin createFromResultSet (ResultSet rs) {
        VitalRangeAdmin vitalRangeAdmin = new VitalRangeAdmin();

        try {
            vitalRangeAdmin.setId(rs.getInt("id"));
            vitalRangeAdmin.setUsername(rs.getString("username"));
            vitalRangeAdmin.setChangeDate(rs.getString("changeDate"));
            vitalRangeAdmin.setUserId(rs.getInt("userId"));
            vitalRangeAdmin.setChangedData(rs.getString("changedData"));
        } catch (SQLException e) {
            e.printStackTrace();
        }

        return vitalRangeAdmin;
    }

}
