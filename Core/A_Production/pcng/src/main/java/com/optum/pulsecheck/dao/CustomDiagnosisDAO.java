package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.CustomDiagnosis;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 12/4/14.
 */
public class CustomDiagnosisDAO extends BaseDAO {

    public static final int CUSTOM_DIAGNOSIS_CODE_SYSTEM = 21;

    public static CustomDiagnosis createNewCustomDiagnosis(CustomDiagnosis diagnosis) throws DAOException {

        String sql = "INSERT INTO icd"
                    + "(code, type, name, status, valid, code_system, alternate_name)"
                    + "VALUES(?, 'I', ?, 'A', 'A', 21, ?)";

        DAOException daoExcep = null;
        try (Connection conn = getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql);) {
            int count = 0;
            stmt.setString(++count, diagnosis.getCode());
            stmt.setString(++count, diagnosis.getName());
            stmt.setString(++count, diagnosis.getAlternateName());

            stmt.executeUpdate();

            conn.close();
        } catch (SQLException e) {
            // TODO Auto-generated catch block
            e.printStackTrace();
            daoExcep = new DAOException(e.getMessage());
        }

        if (daoExcep != null) {
            throw daoExcep;
        }

        return diagnosis;
    }

    public static List<CustomDiagnosis> searchForCustomDiagnosisByCodeOrName(String code, String name, ResultsOptions resultsOptions) throws DAOException {

        String sql = "SELECT";
        if (resultsOptions.getLimit() > 0) {
            sql += " TOP " + resultsOptions.getLimit();
        }


        sql += " * FROM icd WHERE code_system = ? AND (";

        int columns = 0;

        if (code != null) {
            sql += "code LIKE ?";
            columns++;
        }

        if (name != null) {
            if (columns > 0) {
                sql += " OR";
            }
            sql += " name LIKE ?";
            columns++;
        }

        sql += ")";

        if (resultsOptions.getFilters().size() > 0) {
            sql +=  " AND status = ?";
        }

        DAOException daoExcep = null;

        List<CustomDiagnosis> diagnoses = new ArrayList<>();

        try (Connection conn = getConnection();

            PreparedStatement stmt = conn.prepareStatement(sql);){
            int count = 0;

            stmt.setInt(++count, CUSTOM_DIAGNOSIS_CODE_SYSTEM);

            if (code != null) {
                stmt.setString(++count, code);
            }

            if (name != null) {
                stmt.setString(++count, name);
            }

            if (resultsOptions.getFilters().size() > 0) {
                stmt.setString(++count, resultsOptions.getFilters().get(0).getFilter());
            }

            ResultSet rs = stmt.executeQuery();
            while (rs.next()) {
                diagnoses.add(createCustomDiagnosisFromResultSet(rs));
            }

            conn.close();
            return diagnoses;
        }
        catch( SQLException e) {
            e.printStackTrace();
            daoExcep = new DAOException(e.getMessage());
        }

        if (daoExcep != null) {
            throw daoExcep;
        }

        return null;

    }

    public static CustomDiagnosis getCustomDiagnosisByCode(String code) {

        String sql = "SELECT * FROM icd where code_system = ? AND code = ?";

        try (Connection conn = getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql);) {

            int count = 0;
            stmt.setInt(++count, CUSTOM_DIAGNOSIS_CODE_SYSTEM);
            stmt.setString(++count, code);

            ResultSet rs = stmt.executeQuery();
            if (rs.next()) {
                return createCustomDiagnosisFromResultSet(rs);
            }
        } catch (SQLException e) {
            // TODO Auto-generated catch block
            e.printStackTrace();
        }
        return null;
    }

    public static CustomDiagnosis updateCustomDiagnosis(CustomDiagnosis diagnosis) {
        String sql = "UPDATE icd SET name = ?, status = ? WHERE code = ? AND code_system = ?";

        try (Connection conn = getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql);) {

            int count = 0;
            stmt.setString(++count, diagnosis.getName());
            stmt.setString(++count, diagnosis.getStatus());
            stmt.setString(++count, diagnosis.getCode());
            stmt.setInt(++count, CUSTOM_DIAGNOSIS_CODE_SYSTEM);

            stmt.executeUpdate();
            conn.close();
            return diagnosis;

        } catch (SQLException e) {
            // TODO Auto-generated catch block
            e.printStackTrace();
        }
        return null;
    }

    public static List<CustomDiagnosis> extractCustomDiagnosisCodeSet() {
         String sql = "SELECT * FROM icd WHERE code_system = ? ORDER BY code ASC, name ASC";


        List<CustomDiagnosis> diagnoses = new ArrayList<>();
        try (Connection conn = getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql);){
            int count = 0;

            stmt.setInt(++count, CUSTOM_DIAGNOSIS_CODE_SYSTEM);


            ResultSet rs = stmt.executeQuery();
            while (rs.next()) {
                diagnoses.add(createCustomDiagnosisFromResultSet(rs));
            }
            conn.close();
            return diagnoses;

        }
        catch (SQLException e) {
            e.printStackTrace();
            return null;
        }
    }

    public static int getTotalDiagnosisCount() {

        String sql = "SELECT count(code) as total FROM icd WHERE code_system = ?";

        try (Connection conn = getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql);) {

            int count = 0;

            stmt.setInt(++count, CUSTOM_DIAGNOSIS_CODE_SYSTEM);

            ResultSet rs = stmt.executeQuery();

            if (rs.next()) {
                return rs.getInt("total");
            } else {
                return -1;
            }

        }
        catch (SQLException e) {
            e.printStackTrace();
            return -1;
        }

    }




    private static CustomDiagnosis createCustomDiagnosisFromResultSet(ResultSet rs) {
        CustomDiagnosis diagnosis = new CustomDiagnosis();

        try {
            diagnosis.setCode(rs.getString("code"));
            diagnosis.setName(rs.getString("name"));
            diagnosis.setType(rs.getString("type"));
            diagnosis.setStatus(rs.getString("status"));
            diagnosis.setValid(rs.getString("valid"));
            diagnosis.setCodeSystem(rs.getInt("code_system"));
            diagnosis.setAlternateName(rs.getString("alternate_name"));

        }
        catch (SQLException e) {
            e.printStackTrace();
        }

        return diagnosis;
    }
}
