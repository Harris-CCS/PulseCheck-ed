package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.VitalRange;
import com.optum.pulsecheck.model.VitalRangeType;
import com.optum.pulsecheck.model.VitalType;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;


public class VitalRangeDAO extends BaseDAO {

    public static List<VitalRange> getAllForSite(int site) throws DAOException {
        String sql = "SELECT vital_types.name as vital_type_name, vital_range_types.name AS vital_range_name, vital_ranges.*"
                    + " FROM vital_ranges"
                    + " LEFT JOIN vital_range_types ON vital_range_types.id = vital_ranges.rangeTypeId"
                    + " LEFT JOIN vital_types ON vital_types.id = vital_ranges.typeId"
                    + " WHERE site = ?"
                    + " ORDER BY ageStart, vital_types.position, vital_range_types.position";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, site);

            ResultSet rs = statement.executeQuery();

            List<VitalRange> vitalRanges = new ArrayList<>();

            while(rs.next()) {
                vitalRanges.add(createFromFullResultSet(rs));
            }

            rs.close();
            return vitalRanges;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }

    public static VitalRange updateRange(VitalRange vitalRange) throws DAOException {
        String sql = "UPDATE vital_ranges set value = ? WHERE id = ? AND site = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setDouble(++counter, vitalRange.getValue());
            statement.setInt(++counter, vitalRange.getId());
            statement.setInt(++counter, vitalRange.getSite());

            statement.execute();

            return vitalRange;
        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }


    private static VitalRange createFromFullResultSet(ResultSet rs) {
        VitalRange vitalRange = new VitalRange();

        try {
            vitalRange.setId(rs.getInt("id"));
            vitalRange.setAgeStart(rs.getInt("ageStart"));
            vitalRange.setAgeEnd(rs.getInt("ageEnd"));
            vitalRange.setValue(rs.getDouble("value"));
            vitalRange.setSite(rs.getInt("site"));

            VitalType vitalType = new VitalType();
            vitalType.setName(rs.getString("vital_type_name"));
            vitalRange.setType(vitalType);

            VitalRangeType vitalRangeType = new VitalRangeType();
            vitalRangeType.setName(rs.getString("vital_range_name"));
            vitalRange.setRangeType(vitalRangeType);

        } catch (SQLException e) {
            e.printStackTrace();
        }

        return vitalRange;
    }

}
