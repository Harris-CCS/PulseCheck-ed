package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.LACAuditEntry;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;
import com.optum.pulsecheck.model.User;

public class LACAuditLogDAO extends BaseDAO {
  public static void writeLog(LACAuditEntry entry) {
    String sql = "INSERT INTO lac_audit_log (usr, event_time, site, staff_num, validating_npi, rcopia_username) VALUES (?, GETDATE(), ?, ?, ?, ?)";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
      stmt.setInt(1, entry.getUser().getId());
      stmt.setInt(2, entry.getSite());
      stmt.setInt(3, entry.getStaffNum());
      stmt.setString(4, entry.getValidatingNpi());
      stmt.setString(5, entry.getRcopiaUsername());
      stmt.executeUpdate();
    } catch (SQLException e) {
      e.printStackTrace();
    }
  }
}