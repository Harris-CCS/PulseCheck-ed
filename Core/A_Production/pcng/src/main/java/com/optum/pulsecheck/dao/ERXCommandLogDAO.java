package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;

import com.optum.pulsecheck.dao.ERXDebugLogDAO;
// example:    ERXDebugLogDAO.writeLog("0", "ibex = ''");

public class ERXCommandLogDAO extends BaseDAO {
  public static void writeLog(String ibex, String command, String status, String xmlSent, String xmlReceived) {
    
    String sql = "INSERT INTO rcopia_erx_log (timestamp, ibex, rcopia, command, status, xml_sent, xml_received) VALUES (GETDATE(), ?, ?, ?, ?, ?, ?)";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
      stmt.setString(1, ibex != null ? ibex :  "");
      stmt.setString(2, "");
      stmt.setString(3, command);
      stmt.setString(4, status);
      stmt.setString(5, xmlSent);
      stmt.setString(6, xmlReceived);
      stmt.executeUpdate();
    } catch (SQLException e) {
      e.printStackTrace();
    }
  }
}