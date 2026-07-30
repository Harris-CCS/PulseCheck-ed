package com.optum.pulsecheck.dao;

import com.optum.pulsecheck.model.SiteSetting;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 12/12/14.
 */
public class SiteSettingsDAO extends BaseDAO{

    public static List<SiteSetting> getSiteSettings(int site) throws DAOException{
        String sql = "SELECT * FROM site_settings WHERE site = 0 OR site = ?";

        List<SiteSetting> settings = new ArrayList<SiteSetting>();
        try(Connection conn = getConnection();
            PreparedStatement stmt = conn.prepareStatement(sql)) {

            int count = 0;

            stmt.setInt(++count, site);

            ResultSet rs = stmt.executeQuery();

            while(rs.next()) {
                settings.add(createSiteSettingFromResultSet(rs));
            }

            return settings;
        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }



    }

    private static SiteSetting createSiteSettingFromResultSet(ResultSet rs) throws DAOException {
        SiteSetting setting = new SiteSetting();

        try {
            setting.setKey(rs.getString("key"));
            setting.setValue(rs.getString("value"));
            setting.setSite(rs.getInt("site"));
        }
        catch(SQLException e) {
           throw new DAOException(e.getMessage());
        }

        return setting;

    }

}
