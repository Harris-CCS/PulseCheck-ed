package com.optum.pulsecheck.dao;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

public class ErxUpdateEventDAO extends BaseDAO {

	public static void addEvent(String rcopiaId, String eventCode, String eventAction, String eventReason) {
    SimpleDateFormat DATE_FORMAT = new SimpleDateFormat("MM/dd/yyyy HH:mm:ss");

    String date = DATE_FORMAT.format(new Date());
    String sql = "INSERT INTO ibex..rcopia_erx_events (rcopia, event_date, event_code, event_type, action, reason) VALUES (?, ?, ?, ?, ?, ?)";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, rcopiaId);
			stmt.setString(2, date);
      stmt.setString(3, eventCode);
      stmt.setString(4, "X");
      stmt.setString(5, eventAction);
      stmt.setString(6, eventReason);

			ResultSet rs = stmt.executeQuery();
		} catch (SQLException e) {
			e.printStackTrace();
		}
	}
}

