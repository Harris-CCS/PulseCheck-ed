package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.Snomed;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

/**
 * Created by zsyed1 on 2/17/15.
 */
public class SnomedDAO extends BaseDAO {

    public static Snomed getSnomedForCodeAndCodeSystem(String code, int codeSystem) throws DAOException {

        String sql = "SELECT code, snomed_code, code_system FROM dxs_snomed WHERE code = ? AND code_system = ?";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, code);
            statement.setInt(++counter, codeSystem);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return createSnomedFromResultSet(rs);
            }

            return null;

        } catch (SQLException e) {
            e.printStackTrace();

            throw new DAOException(e.getMessage());
        }
    }

    public static Snomed createSnomed(Snomed snomed) throws DAOException {
        String sql = "INSERT INTO dxs_snomed (code, snomed_code, code_system) VALUES (?, ?, ?)";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, snomed.getCode());
            statement.setString(++counter, snomed.getSnomed());
            statement.setInt(++counter, snomed.getCodeSystem());

            statement.execute();

            return snomed;

        } catch (SQLException e) {
            e.printStackTrace();

            throw new DAOException(e.getMessage());
        }
    }


    public static Snomed updateSnomed(Snomed snomed) throws DAOException {
        String sql = "UPDATE dxs_snomed SET snomed_code = ? WHERE code = ? AND code_system = ?";

        Snomed existingSnomed = getSnomedForCodeAndCodeSystem(snomed.getCode(), snomed.getCodeSystem());

        if (existingSnomed == null) {
            return createSnomed(snomed);
        }

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, snomed.getSnomed());
            statement.setString(++counter, snomed.getCode());
            statement.setInt(++counter, snomed.getCodeSystem());

            statement.execute();

            return snomed;

        } catch (SQLException e) {
            e.printStackTrace();

            throw new DAOException(e.getMessage());
        }
    }

    public static Snomed deleteSnomed(Snomed snomed) throws DAOException {
        String sql = "DELETE FROM dxs_snomed WHERE code = ? AND code_system = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, snomed.getCode());
            statement.setInt(++counter, snomed.getCodeSystem());

            statement.execute();

            return snomed;

        } catch (SQLException e) {
            e.printStackTrace();

            throw new DAOException(e.getMessage());
        }
    }


    private static Snomed createSnomedFromResultSet(ResultSet rs) {

        Snomed snomed = new Snomed();

        try {
            snomed.setCode(rs.getString("code"));
            snomed.setSnomed(rs.getString("snomed_code"));
            snomed.setCodeSystem(rs.getInt("code_system"));

        } catch (SQLException e ) {
            e.printStackTrace();
        }

        return snomed;

    }

}

