package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import javax.naming.Context;
import javax.naming.InitialContext;
import javax.naming.NamingException;
import javax.sql.DataSource;

public class BaseDAO {
	
	public static final String MAIN_DB = "java:comp/env/jdbc/ibex";
	public static final String INTERFACE_DB = "java:comp/env/jdbc/touchpoint";
	
	protected static Connection getConnection() {
		return getConnection(MAIN_DB);
	}
	
	protected static Connection getConnection(String name) {
		Connection conn = null;
		try {
			Context ctx = new InitialContext();
			DataSource ds = (DataSource) ctx.lookup(name);
			conn = ds.getConnection();
		} catch (NamingException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return conn;
	}
	
	protected static Map<String, String> resultToMap(ResultSet rs, List<String> items) {
		Map<String, String> resultMap = new HashMap<>();
		for (String item : items) {
			try {
				resultMap.put(item, rs.getString(item));
			} catch (SQLException e) {
				// TODO handle exception
				e.printStackTrace();
			}
		}
		return resultMap;
	}
	
	protected static String escapeWildcards(String searchTerm) {
		return searchTerm.replaceAll("([\\[%_])", "[$1]");
	}
}
