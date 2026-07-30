package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.ComplaintCode;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 2/4/15.
 */
public class ComplaintCodeDAO extends BaseDAO{


    public static List<ComplaintCode> getCodesByComplaintId(int complaintId) {
        String sql = "SELECT id, complaint_id, code_system, code from complaint_codes" +
                " WHERE complaint_id = ?";

        try(Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);
        ){

            int counter = 0;

            statement.setInt(++counter, complaintId);

            ResultSet rs = statement.executeQuery();

            List<ComplaintCode> codes = new ArrayList<>();

            while(rs.next()) {
                codes.add(createComplaintCodeFromResultSet(rs));
            }

            rs.close();
            return codes;

        } catch(SQLException e) {
            e.printStackTrace();
            return null;
        }

    }


    public static ComplaintCode updateCode(ComplaintCode code) {
        String sql = "UPDATE complaint_codes SET code = ? WHERE complaint_id = ? AND id = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, code.getCode());
            statement.setInt(++counter, code.getComplaintId());
            statement.setInt(++counter, code.getId());

            statement.executeUpdate();

            return code;


        } catch (SQLException e) {
            e.printStackTrace();
            return null;
        }
    }


    public static ComplaintCode createCode(ComplaintCode code) {
        String sql = "INSERT INTO complaint_codes (complaint_id, code_system, site, code)" +
                    " VALUES(?, ?, ?, ?)";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, code.getComplaintId());
            statement.setInt(++counter, code.getCodeSystem().getId());
            statement.setInt(++counter, code.getSite());
            statement.setString(++counter, code.getCode());

            statement.executeQuery();

            return code;

        } catch (SQLException e) {
            e.printStackTrace();
            return null;
        }
    }


    public static ComplaintCode deleteCode(ComplaintCode code) {
        String sql = "DELETE FROM complaint_codes WHERE id = ? AND complaint_id = ? AND code = ?";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, code.getId());
            statement.setInt(++counter, code.getComplaintId());
            statement.setString(++counter, code.getCode());

            statement.executeQuery();

            return code;

        } catch (SQLException e) {
            e.printStackTrace();
            return null;
        }
    }

    private static ComplaintCode createComplaintCodeFromResultSet(ResultSet rs) {

        ComplaintCode complaintCode = new ComplaintCode();

        try {

            complaintCode.setId(rs.getInt("id"));
            complaintCode.setCode(rs.getString("code"));
            complaintCode.setComplaintId(rs.getInt("complaint_id"));

            try {
                complaintCode.setCodeSystem(CodeSystemDAO.loadCodeSystemById(rs.getInt("code_system")));
            } catch (DAOException e) {

            }


        } catch (SQLException e) {
            e.printStackTrace();
        }

        return complaintCode;

    }
}
