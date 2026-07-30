package com.optum.pulsecheck.dao;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

import com.optum.pulsecheck.dao.ErxUpdateEventDAO;

public class ErxDeleteDAO extends BaseDAO {

	public static void updateOrder(String orderId, String rcopiaId, String eventCode, String eventAction, String eventReason) {
		String sql = "UPDATE rx SET erx_event = ? WHERE order_number = ?";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, eventReason);
			stmt.setString(2, orderId);
			ResultSet rs = stmt.executeQuery();
		} catch (SQLException e) {
			e.printStackTrace();
		}
    ErxUpdateEventDAO.addEvent(rcopiaId, eventCode, eventAction, eventReason);
  }
 
	public static void failOrder(String orderId, String rcopiaId, String eventCode, String eventReason) {
		String sql = "UPDATE rx SET erx_status = ?, erx_event = ? WHERE order_number = ?";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, "E");
			stmt.setString(2, eventReason);
			stmt.setString(3, orderId);
			ResultSet rs = stmt.executeQuery();
		} catch (SQLException e) {
			e.printStackTrace();
		}
    ErxUpdateEventDAO.addEvent(rcopiaId, eventCode, "", eventReason);
  }
}

