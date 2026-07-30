package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.NACRSCodeSet;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by jhoos on 6/7/17.
 */
public class NACRSCodeSetDAO extends BaseDAO {

    public static List<NACRSCodeSet> searchByCodeOrName(String code, String complaint, ResultsOptions resultsOptions) throws DAOException{
        String sql = "SELECT TOP(" + resultsOptions.getLimit() + ") ";
        sql       += "* FROM ectas_complaint_codes " +
                     "WHERE ";

        if (code != null) {
            sql += "code LIKE ? ";
            if (complaint != null) {
                sql += "AND ";
            }
        }
        
        if (complaint != null) {
            sql += "complaint LIKE ? ";
        }

        sql += "ORDER BY complaint";

        List<NACRSCodeSet> codes = new ArrayList<>();

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int count = 0;

            if (code != null) {
                statement.setString(++count, code);
            }

            if (complaint != null) {
                statement.setString(++count, complaint);
            }

            ResultSet rs = statement.executeQuery();
            while(rs.next()) {
                codes.add(createNACRSCodeSetFromResultSet(rs));
            }

            return codes;
        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    public static NACRSCodeSet createNewNACRSCodeSet(NACRSCodeSet CodeSet) throws DAOException {
        String sql = "INSERT INTO ectas_complaint_codes (code, complaint) VALUES(?, ?)";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);){
            int counter = 0;

            statement.setString(++counter, CodeSet.getCode());
            statement.setString(++counter, CodeSet.getComplaint());

            statement.executeUpdate();

            connection.close();
        } catch (SQLException e) {
            throw new DAOException(e.getMessage());
        }

        return CodeSet;
    }

    public static NACRSCodeSet updateNACRSCodeSet(NACRSCodeSet CodeSet) throws DAOException {
        String sql = "UPDATE ectas_complaint_codes SET complaint = ?, code = ?, status = ? " +
                     "WHERE id = ?";

        try (Connection connection = getConnection();
             PreparedStatement codesStatement = connection.prepareStatement(sql);){

            int counter = 0;

            codesStatement.setString(++counter, CodeSet.getComplaint());
            codesStatement.setString(++counter, CodeSet.getCode());
            codesStatement.setString(++counter, CodeSet.getStatus());
            codesStatement.setInt(++counter, CodeSet.getId());

            codesStatement.executeUpdate();

        } catch (SQLException e) {
            throw new DAOException(e.getMessage());
        }

        return CodeSet;
    }

    public static NACRSCodeSet getNACRSCodeSetById(int id) throws DAOException {
        String sql = "SELECT * FROM ectas_complaint_codes " +
                     "WHERE id = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, id);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return createNACRSCodeSetFromResultSet(rs);
            }

        } catch (SQLException e) {
            throw new DAOException(e.getMessage());
        }

        return null;
    }

    public static NACRSCodeSet deleteNACRSCodeSet(NACRSCodeSet CodeSet) throws DAOException {
        String sql = "DELETE FROM ectas_complaint_codes WHERE id = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, CodeSet.getId());

            statement.executeUpdate();

            return CodeSet;


        } catch (SQLException e ){
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    public static int getCountOfCodeSet() throws DAOException{
        String sql = "SELECT count(*) as count FROM ectas_complaint_codes WHERE status=?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, NACRSCodeSet.STATUS_ACTIVE);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return rs.getInt("count");
            }

            throw new DAOException("Could not determine count of ectas_complaint_codes table");

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    private static NACRSCodeSet createNACRSCodeSetFromResultSet(ResultSet rs) {
        NACRSCodeSet codes = new NACRSCodeSet();

        try {
            codes.setId(rs.getInt("id"));
            codes.setCode(rs.getString("code"));
            codes.setComplaint(rs.getString("complaint"));
            codes.setStatus(rs.getString("status"));

        }
        catch (SQLException e) {
            e.printStackTrace();
        }

        return codes;
    }

}

