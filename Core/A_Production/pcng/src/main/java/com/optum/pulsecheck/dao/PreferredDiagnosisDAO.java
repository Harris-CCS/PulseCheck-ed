package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.CodeSystem;
import com.optum.pulsecheck.model.PreferredDiagnosis;
import com.optum.pulsecheck.model.Snomed;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 1/6/15.
 */
public class PreferredDiagnosisDAO extends BaseDAO {

    public static List<PreferredDiagnosis> searchByCodeOrName(String code, String name, List<CodeSystem> codeSystems, ResultsOptions resultsOptions) throws DAOException{
        String sql = "SELECT TOP(" + resultsOptions.getLimit() + ") ";

        sql += " dxs.num, dxs.code, dxs.name as pref_name, dxs.code_system, " +
                    "icd.name, icd.alternate_name, dxs_snomed.snomed_code as snomed" +
                " FROM dxs" +
                " LEFT JOIN dxs_snomed ON dxs_snomed.code = dxs.code AND dxs_snomed.code_system = dxs.code_system" +
                " LEFT JOIN icd ON icd.code = dxs.code AND icd.code_system = dxs.code_system" +
                " WHERE dxs.code_system IN (";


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
            sql += " AND dxs.code LIKE ?";
        }

        if (name != null) {
            sql += " AND dxs.name LIKE ?";
        }

        sql += " ORDER BY pref_name, name";

        List<PreferredDiagnosis> diagnoses = new ArrayList<>();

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



            ResultSet rs = statement.executeQuery();
            while(rs.next()) {
                diagnoses.add(createPreferredDiagnosisFromResultSet(rs));
            }

            return diagnoses;
        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    public static PreferredDiagnosis createNewPreferredDiagnosis(PreferredDiagnosis preferredDiagnosis) throws DAOException {
        String preferredDiagnosisSql = "INSERT INTO dxs (code, name, code_system) VALUES(?, ?, ?)";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(preferredDiagnosisSql);){
            if (!preferredDiagnosis.getSnomed().equalsIgnoreCase("")) {

                Snomed snomed = new Snomed();

                snomed.setCode(preferredDiagnosis.getCode());
                snomed.setSnomed(preferredDiagnosis.getSnomed());
                snomed.setCodeSystem(preferredDiagnosis.getCodeSystem().getId());

                SnomedDAO.createSnomed(snomed);
            }

            int counter = 0;

            statement.setString(++counter, preferredDiagnosis.getCode());
            statement.setString(++counter, preferredDiagnosis.getName());
            statement.setInt(++counter, preferredDiagnosis.getCodeSystem().getId());

            statement.executeUpdate();




            connection.close();
        } catch (SQLException e) {
            throw new DAOException(e.getMessage());
        }

        return preferredDiagnosis;
    }

    public static PreferredDiagnosis updatePreferredDiagnosis(PreferredDiagnosis preferredDiagnosis) throws DAOException {
        String sql = "UPDATE dxs SET name = ?" +
                    " WHERE num = ? AND code = ? AND code_system = ?";

        try (Connection connection = getConnection();
             PreparedStatement diagnosisStatement = connection.prepareStatement(sql);){

           int counter = 0;

            diagnosisStatement.setString(++counter, preferredDiagnosis.getName());
            diagnosisStatement.setInt(++counter, preferredDiagnosis.getId());
            diagnosisStatement.setString(++counter, preferredDiagnosis.getCode());
            diagnosisStatement.setInt(++counter, preferredDiagnosis.getCodeSystem().getId());

            diagnosisStatement.executeUpdate();

            Snomed snomed = new Snomed();
            snomed.setCode(preferredDiagnosis.getCode());
            snomed.setCodeSystem(preferredDiagnosis.getCodeSystem().getId());
            if (preferredDiagnosis.getSnomed().equalsIgnoreCase("")) {
                SnomedDAO.deleteSnomed(snomed);
            } else {
                snomed.setSnomed(preferredDiagnosis.getSnomed());
                SnomedDAO.updateSnomed(snomed);
            }

        } catch (SQLException e) {
            throw new DAOException(e.getMessage());
        }

        return preferredDiagnosis;
    }

    public static PreferredDiagnosis getPreferredDiagnosisById(int id) throws DAOException {
        String sql = "SELECT dxs.num, dxs.code, dxs.code_system, dxs.name as pref_name, dxs_snomed.snomed_code as snomed" +
                " FROM dxs" +
                " LEFT JOIN dxs_snomed ON dxs_snomed.code = dxs.code" +
                " WHERE dxs.num = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, id);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return createPreferredDiagnosisFromResultSet(rs);
            }

        } catch (SQLException e) {
            throw new DAOException(e.getMessage());
        }

        return null;
    }


    public static PreferredDiagnosis deletePreferredDiagnosis(PreferredDiagnosis preferredDiagnosis) throws DAOException {
        String sql = "DELETE FROM dxs WHERE num = ? AND code = ? AND code_system = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, preferredDiagnosis.getId());
            statement.setString(++counter, preferredDiagnosis.getCode());

            statement.setInt(++counter, preferredDiagnosis.getCodeSystem().getId());

            statement.executeUpdate();

            Snomed snomed = new Snomed();
            snomed.setCode(preferredDiagnosis.getCode());
            snomed.setSnomed(preferredDiagnosis.getSnomed());
            snomed.setCodeSystem(preferredDiagnosis.getCodeSystem().getId());

            SnomedDAO.deleteSnomed(snomed);

            return preferredDiagnosis;


        } catch (SQLException e ){
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    public static List<PreferredDiagnosis> extractPreferredDiagnosisCodeSet(List<CodeSystem> codeSystems) throws DAOException {


        String sql = "SELECT dxs.num, dxs.code, dxs.name as pref_name, dxs_snomed.snomed_code as snomed, dxs.code_system" +
                " FROM dxs" +
                " LEFT JOIN dxs_snomed ON dxs_snomed.code = dxs.code" +
                " WHERE dxs.code_system IN (";

        int systems = codeSystems.size();
        while (systems > 0) {
            systems--;

            sql += "?";

            if (systems != 0) {
                sql += ", ";
            }
        }

        sql += ") ORDER BY dxs.code, pref_name";

        try(Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql)) {

            int count = 0;

            for (CodeSystem codeSystem : codeSystems) {
                statement.setInt(++count, codeSystem.getId());
            }

            ResultSet rs = statement.executeQuery();
            List<PreferredDiagnosis> diagnoses = new ArrayList<>();

            while(rs.next()) {
                diagnoses.add(createPreferredDiagnosisFromResultSet(rs));
            }

            return diagnoses;

        } catch (SQLException e) {
            e.printStackTrace();

            throw new DAOException(e.getMessage());
        }

    }


    public static int getCountOfCodeSet() throws DAOException{
        String sql = "SELECT count(num) as count FROM dxs" +
                     " WHERE code_system IN (?, ?, ?)";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, CodeSystem.ICD9);
            statement.setInt(++counter, CodeSystem.ICD10);
            statement.setInt(++counter, CodeSystem.CUSTOM_DIAGNOSIS);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                return rs.getInt("count");
            }

            throw new DAOException("Could not determine count of dxs table");

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    private static PreferredDiagnosis createPreferredDiagnosisFromResultSet(ResultSet rs) {
        PreferredDiagnosis diagnosis = new PreferredDiagnosis();

        try {
            diagnosis.setId(rs.getInt("num"));
            diagnosis.setCode(rs.getString("code"));
            diagnosis.setName(rs.getString("pref_name"));
            diagnosis.setSnomed(rs.getString("snomed"));


            try {
                diagnosis.setAlternateName(rs.getString("alternate_name"));
            } catch (SQLException e) {
                // No column alternate_name
            }

            CodeSystem codeSystem = CodeSystemDAO.loadCodeSystemById(rs.getInt("code_system"));
            diagnosis.setCodeSystem(codeSystem);

        }
        catch (SQLException e) {
            e.printStackTrace();
        }
        catch (DAOException e) {
            e.printStackTrace();
        }

        return diagnosis;
    }




}

