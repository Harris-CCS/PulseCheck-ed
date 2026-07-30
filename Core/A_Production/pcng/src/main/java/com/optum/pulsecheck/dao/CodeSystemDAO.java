package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.CodeSystem;
import com.optum.pulsecheck.model.Site;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

/**
 * Created by zsyed1 on 1/7/15.
 */
public class CodeSystemDAO extends BaseDAO {

    public static CodeSystem loadCodeSystemById(int id) throws DAOException {

        String sql = "SELECT * FROM code_systems WHERE id = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql)) {

            int count = 0;
            statement.setInt(++count, id);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return createCodeSystemFromResultSet(rs);
            }


        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

        return null;
    }

    private static CodeSystem createCodeSystemFromResultSet(ResultSet rs) {

        try {
            CodeSystem codeSystem = new CodeSystem();
            codeSystem.setId(rs.getInt("id"));
            codeSystem.setName(rs.getString("name"));
            codeSystem.setOid(rs.getString("oid"));
            codeSystem.setDisplay(rs.getString("display"));

            return codeSystem;
        } catch (SQLException e) {
            e.printStackTrace();
            return null;
        }
    }

}
