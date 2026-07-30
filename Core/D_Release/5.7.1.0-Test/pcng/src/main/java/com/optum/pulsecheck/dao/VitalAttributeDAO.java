package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.VitalAttribute;

import java.sql.*;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 2/19/15.
 */
public class VitalAttributeDAO extends BaseDAO {

    public static List<VitalAttribute> getVitalAttributesForType(int parentId, boolean activeOnly) throws DAOException {
        String sql = "SELECT * " +
                    "FROM vital_sign_attributes " +
                    "WHERE parentId = ? ";
        if (activeOnly) {
            sql += "AND status <> 'I' ";
        }
        sql += "ORDER BY name";

        try (Connection connection = getConnection();
        PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
            statement.setInt(++counter, parentId);

            ResultSet rs = statement.executeQuery();

            List<VitalAttribute> vitalAttributes = new ArrayList<>();

            while (rs.next()) {
                vitalAttributes.add(createVitalAttributeFromResultSet(rs));
            }

            rs.close();

            return vitalAttributes;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }


    public static VitalAttribute getVitalAttribute (int id) throws DAOException {
        String sql = "SELECT * " +
                "FROM vital_sign_attributes " +
                "WHERE id = ? ";
        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
            statement.setInt(++counter, id);

            ResultSet rs = statement.executeQuery();

            if (rs.next()) {
                VitalAttribute vitalAttribute =  createVitalAttributeFromResultSet(rs);
                rs.close();
                return vitalAttribute;
            }

            rs.close();

            return null;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }


    public static VitalAttribute updateAttribute(VitalAttribute vitalAttribute) throws DAOException {
        String sql = "UPDATE vital_sign_attributes" +
                " SET name = ?, status = ?, position = ?, type = ?" +
                " WHERE id = ?";

        try (Connection connection = getConnection();
        PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setString(++counter, vitalAttribute.getName());
            statement.setString(++counter, vitalAttribute.getStatus());
            statement.setInt(++counter, vitalAttribute.getPosition());
            statement.setInt(++counter, vitalAttribute.getType());
            statement.setInt(++counter, vitalAttribute.getId());

            statement.executeUpdate();

            return vitalAttribute;

        } catch(SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }


    public static VitalAttribute createAttribute(VitalAttribute vitalAttribute) throws DAOException {
        String sql = "INSERT INTO vital_sign_attributes (parentId, name, status, position, code, type)" +
                     " OUTPUT INSERTED.ID" +
                     " VALUES(?, ?, ?, ?, ?, ?)";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;

            statement.setInt(++counter, vitalAttribute.getParentId());
            statement.setString(++counter, vitalAttribute.getName());
            statement.setString(++counter, vitalAttribute.getStatus());
            statement.setInt(++counter, vitalAttribute.getPosition());
            statement.setString(++counter, vitalAttribute.getCode());
            statement.setInt(++counter, vitalAttribute.getType());

            ResultSet rs = statement.executeQuery();
            if (rs.next()) {
                vitalAttribute.setId(rs.getInt(1));
                rs.close();
            }

            return vitalAttribute;

        } catch(SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }


    private static VitalAttribute createVitalAttributeFromResultSet(ResultSet rs) {
        VitalAttribute vitalAttribute = new VitalAttribute();

        try {
            vitalAttribute.setId(rs.getInt("id"));
            vitalAttribute.setParentId(rs.getInt("parentId"));
            vitalAttribute.setName(rs.getString("name"));
            vitalAttribute.setStatus(rs.getString("status"));
            vitalAttribute.setPosition(rs.getInt("position"));
            vitalAttribute.setType(rs.getInt("type"));
            vitalAttribute.setCode(rs.getString("code").toUpperCase());
        } catch (SQLException e) {
            e.printStackTrace();
        }

        return vitalAttribute;

    }
}
