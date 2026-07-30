package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.VitalSign;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 2/19/15.
 */
public class VitalSignDAO extends BaseDAO {

    public static VitalSign getById(int id) throws DAOException {

        String sql = "SELECT id, name, site, enabled FROM vital_signs WHERE id = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, id);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                VitalSign vitalSign = createVitalSignFromResultSet(rs);
                rs.close();
                return vitalSign;
            }
            rs.close();

            return null;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }

    public static List<VitalSign> getAllForSite(int site, boolean activeOnly) throws DAOException {

        String sql = "SELECT id, name, site, enabled FROM vital_signs WHERE site = ? ORDER BY position";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, site);

            ResultSet rs = statement.executeQuery();

            List<VitalSign> vitalSigns = new ArrayList<>();
            while(rs.next()) {
                vitalSigns.add(createVitalSignFromResultSet(rs, activeOnly));
            }

            rs.close();

            return vitalSigns;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }




    private static VitalSign createVitalSignFromResultSet(ResultSet rs) {
        return createVitalSignFromResultSet(rs, false);
    }


    private static VitalSign createVitalSignFromResultSet(ResultSet rs, boolean activeOnly) {
        VitalSign vitalSign = new VitalSign();

        try {

            vitalSign.setId(rs.getInt("id"));
            vitalSign.setName(rs.getString("name"));
            vitalSign.setSite(rs.getInt("site"));
            vitalSign.setEnabled(rs.getInt("enabled"));

            try {
                vitalSign.setAttributes(VitalAttributeDAO.getVitalAttributesForType(vitalSign.getId(), activeOnly));
            } catch (DAOException e) {

            }

        } catch (SQLException e) {
            e.printStackTrace();
        }

        return vitalSign;
    }

}
