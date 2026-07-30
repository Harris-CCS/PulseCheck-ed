package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.User;

import com.optum.pulsecheck.Utils;

public class SessionDAO extends BaseDAO {
	
	public static Session getSessionById(String id, String type) {
		Session session = null;
		String sql = "SELECT * FROM ath WHERE athkey = ?";
		try (Connection conn = getConnection();
			 PreparedStatement stmt = conn.prepareStatement(sql);){
			stmt.setString(1, id);
			ResultSet rs = stmt.executeQuery();
			rs.next();
			session = new Session(rs.getString("athkey"),
							      type,
					              rs.getString("generic"),
					              rs.getInt("usr"),
					              rs.getString("ip").trim(),
					              rs.getInt("timestamp"));
			User user = UserDAO.getUserById(session.getUserId());
			session.setUser(user);
			Site site = SiteDAO.findSiteByNumber(user.getSiteId());
			session.setSite(site);
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return session;
	}
	
	public static void updateSessionTimestamp(Session session) {
		String sql = "UPDATE ath SET timestamp = ? WHERE athkey = ?";
		try (Connection conn = getConnection();
		     PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, session.getTimestamp());
			stmt.setString(2, session.getId());
			stmt.executeUpdate();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
	}

	public static Session newSession(int userId, String ip) {
		String sessionId = Session.generateKey();
		int timestamp = (int) (System.currentTimeMillis() / 1000L);
		String generic = "Y";

		Session session = null;

		String sql = "INSERT INTO ath (athkey, usr, ip, timestamp, generic) VALUES (?, ?, ?, ?, ?)";
		try (Connection conn = getConnection();
				 PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, sessionId);
			stmt.setInt(2, userId);
			stmt.setString(3, ip);
			stmt.setInt(4, timestamp);
			stmt.setString(5, generic);
			stmt.executeUpdate();
		} catch (SQLException e) {
			e.printStackTrace();
		}

	  session = getSessionById(sessionId, Session.TYPE_USER);

		return session;
	}
	
	public static void deleteSession(Session session) {
		String sql = "DELETE FROM ath WHERE athkey = ?";
		try (Connection conn = getConnection();
			 PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, session.getId());
			stmt.executeUpdate();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
	}
}
