package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;

import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;
import com.optum.pulsecheck.model.UserSettings;
import com.optum.pulsecheck.model.PulsecheckCredentials;
import com.optum.pulsecheck.web.rest.services.OrderingPhysicianService;

public class UserDAO extends BaseDAO {

	private static User createUser(ResultSet rs) {
		User user = null;
		try {
			String userType = rs.getString("ordonly").equals("Y") 
			                  ? User.TYPE_ORDERING_PHYSICIAN
			                  : rs.getString("type");
			user = new User(rs.getInt("site"),
			                rs.getInt("num"),
			                userType,
			                rs.getString("status"),
					        rs.getString("init"),
					        rs.getString("first"),
					        rs.getString("last"));
			user.setSettings(new UserSettings(rs.getString("timeout")));
			user.setPermissions(new UserPermissions(rs.getString("grid")));
			user.setDirectAddress(rs.getString("direct_address"));
			user.setPassword(rs.getString("password"));
		} catch (SQLException e) {
			e.printStackTrace();
		}
		return user;
	}
	
	public static User getUserById(int id) {
		Connection conn = null;
		ResultSet rs = null;
		User user = null;
		try {
			conn = getConnection();
			String sql = "SELECT * FROM drs WHERE num = ?";
			PreparedStatement stmt = conn.prepareStatement(sql);
			stmt.setInt(1, id);
			rs = stmt.executeQuery();
			if (rs.next()) {
				user = createUser(rs);
			}
			conn.close();
		} catch (SQLException e) {
			e.printStackTrace();
		}
		return user;
	}

	public static User getUserByLogin(int siteId, String username) {
		Connection conn = null;
		ResultSet rs = null;
		User user = null;
		try {
			conn = getConnection();
			String sql = "SELECT * FROM drs WHERE site = ? AND loginid = ?";
			PreparedStatement stmt = conn.prepareStatement(sql);
			stmt.setInt(1, siteId);
			stmt.setString(2, username);
			rs = stmt.executeQuery();
			if (rs.next()) {
				user = createUser(rs);
			}
			conn.close();
		} catch (SQLException e) {
			e.printStackTrace();
		}
		return user;
	}
	
	public static ArrayList<User> findOrderingPhysicians(int siteId, String searchtype) {
		ArrayList<User> users = new ArrayList<>();
		String sql = "SELECT * FROM drs";
		sql = sql + " WHERE site = ? AND type = ? AND status = ?";
		if (searchtype.equals(OrderingPhysicianService.ORDERS)) {
			sql = sql + " AND hospid <> ?";
		}
		sql = sql + " ORDER BY last, first";
		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);
			){
			stmt.setInt(1, siteId);
			stmt.setString(2, User.TYPE_PHYSICIAN);
			stmt.setString(3, "A");
			if (searchtype.equals(OrderingPhysicianService.ORDERS)) {
				stmt.setString(4, "");
			}
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				users.add(createUser(rs));
			}
			conn.close();
		} catch (SQLException e) {
			e.printStackTrace();
		}
		return users;
	}
	
}
