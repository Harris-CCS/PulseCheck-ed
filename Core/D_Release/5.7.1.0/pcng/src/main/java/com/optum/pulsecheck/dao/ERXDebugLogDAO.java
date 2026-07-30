package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;

public class ERXDebugLogDAO extends BaseDAO {
  public static void writeLog(String orderNumber, String logMessage) {
    String sql = "INSERT INTO rcopia_debug_log (timestamp, order_number, message) VALUES (GETDATE(), ?, ?)";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
      stmt.setInt(1, Integer.parseInt(orderNumber));
      stmt.setString(2, logMessage);
      stmt.executeUpdate();
    } catch (SQLException e) {
      e.printStackTrace();
    }
  }
}