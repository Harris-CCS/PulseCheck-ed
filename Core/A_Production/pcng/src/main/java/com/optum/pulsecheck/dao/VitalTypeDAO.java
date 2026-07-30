package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.VitalType;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 3/23/15.
 */
public class VitalTypeDAO extends BaseDAO {

    public static List<VitalType> getVitalTypes() throws DAOException {

        String sql = "SELECT * FROM vital_types ORDER BY position";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            ResultSet rs = statement.executeQuery();

            List<VitalType> vitalTypes = new ArrayList<>();

            while(rs.next()) {
                vitalTypes.add(createFromResultSet(rs));
            }
            rs.close();

            return vitalTypes;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }


        private static VitalType createFromResultSet (ResultSet rs) {
            VitalType vitalType = new VitalType();

            try {

                vitalType.setId(rs.getInt("id"));
                vitalType.setName(rs.getString("name"));
                vitalType.setPosition(rs.getInt("position"));

            } catch (SQLException e) {
                e.printStackTrace();
            }
            return vitalType;
        }

}
