package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.CodeSystem;
import com.optum.pulsecheck.model.ICD;
import com.optum.pulsecheck.model.PreferredDiagnosis;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 1/9/15.
 */
public class ICDDAO extends BaseDAO {

    public static List<ICD> searchICDByCodeOrName(String code, String name, List<CodeSystem> codeSystems, ResultsOptions resultsOptions) throws DAOException {

        String sql = "SELECT TOP(" + resultsOptions.getLimit() + ")";

        sql += " icd.*, code_systems.display FROM icd" +
                " JOIN code_systems ON code_systems.id = icd.code_system" +
                " WHERE icd.code_system IN (";

        int systemsCount = codeSystems.size();
        while (systemsCount > 0) {
            systemsCount--;
            sql += "?";

            if (systemsCount > 0) {
                sql += ", ";
            }
        }

        sql += ")";


        if (code != null) {
            sql += " AND icd.code LIKE ?";
        }

        if (name != null) {
            sql += " AND icd.name LIKE ?";
        }

        sql += " AND icd.status IN (";
        int statusCount = resultsOptions.getFilters().size();
        while (statusCount > 0) {
            statusCount--;
            sql += "?";

            if (statusCount > 0) {
                sql += ", ";
            }
        }

        sql += ")";

        sql += " ORDER BY icd.name";

        List<ICD> icdList = new ArrayList<>();

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int count = 0;

            for (CodeSystem codeSystem : codeSystems) {
                statement.setInt(++count, codeSystem.getId());
            }

            if (code != null) {
                statement.setString(++count, code);
            }

            if (name != null) {
                statement.setString(++count, name);
            }

            for (ResultsFilter statusFilter : resultsOptions.getFilters()) {
                statement.setString(++count, statusFilter.getFilter());
            }



            ResultSet rs = statement.executeQuery();
            while(rs.next()) {
                icdList.add(createICDFromResultSet(rs));
            }

            return icdList;
        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    private static ICD createICDFromResultSet (ResultSet rs) {
        ICD icd = new ICD();

        try {
            icd.setCode(rs.getString("code"));
            icd.setName(rs.getString("name"));
            icd.setType(rs.getString("type"));
            icd.setStatus(rs.getString("status"));
            icd.setValid(rs.getString("valid"));
            icd.setAlternateName(rs.getString("alternate_name"));

            CodeSystem codeSystem = CodeSystemDAO.loadCodeSystemById(rs.getInt("code_system"));
            icd.setCodeSystem(codeSystem);
            return icd;
        } catch (SQLException e) {
            e.printStackTrace();
            return null;
        } catch (DAOException e) {
            e.printStackTrace();
            return null;
        }
    }

}
