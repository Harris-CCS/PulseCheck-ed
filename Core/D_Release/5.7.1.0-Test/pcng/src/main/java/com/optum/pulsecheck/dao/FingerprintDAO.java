package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.Fingerprint;

public class FingerprintDAO extends BaseDAO {
  public static List<Fingerprint> getBySite(int site) {
    List<Fingerprint> fingerprints = new ArrayList<>();
    String sql = "SELECT * FROM fingerprints WHERE site = ?";
    try (Connection con = getConnection(); PreparedStatement stmt = con.prepareStatement(sql);){
      stmt.setInt(1, site);
      ResultSet rs = stmt.executeQuery();
      while (rs.next()) {
        Fingerprint fp = new Fingerprint();
        fp.setId(rs.getInt("id"));
        fp.setSiteId(rs.getInt("site"));
        fp.setUserId(rs.getInt("usr"));
        fp.setFingerIndex(rs.getInt("finger_index"));
        fp.setData(rs.getString("data"));
        fingerprints.add(fp);
      }
      con.close();
    } catch (SQLException e) {
      e.printStackTrace();
    }
    return fingerprints;
  }

  public static List<Fingerprint> getByUser(int user) {
    List<Fingerprint> fingerprints = new ArrayList<>();
    String sql = "SELECT * FROM fingerprints WHERE usr = ?";
    try (Connection con = getConnection(); PreparedStatement stmt = con.prepareStatement(sql);){
      stmt.setInt(1, user);
      ResultSet rs = stmt.executeQuery();
      while (rs.next()) {
        Fingerprint fp = new Fingerprint();
        fp.setId(rs.getInt("id"));
        fp.setSiteId(rs.getInt("site"));
        fp.setUserId(rs.getInt("usr"));
        fp.setFingerIndex(rs.getInt("finger_index"));
        fp.setData(rs.getString("data"));
        fingerprints.add(fp);
      }
      con.close();
    } catch (SQLException e) {
      e.printStackTrace();
    }
    return fingerprints;
  }

  public static boolean register(int site, int userId, String fmd) {
    String sql;
    List<Fingerprint> fingerprints = getByUser(userId);

    if (fingerprints.size() > 0) {
      sql = "UPDATE fingerprints SET data = ? WHERE usr = ?";
    } else {
      sql = "INSERT INTO fingerprints (site, usr, data) VALUES (?, ?, ?)";
    }

    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
      if (fingerprints.size() > 0) {
        stmt.setString(1, fmd);
        stmt.setInt(2, userId);
      } else {
        stmt.setInt(1, site);
        stmt.setInt(2, userId);
        stmt.setString(3, fmd);
      }
      stmt.executeUpdate();
      return true;
    } catch (SQLException e) {
      e.printStackTrace();
    }
    return false;
  }
}