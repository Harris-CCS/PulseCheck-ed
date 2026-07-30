package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.ProcedureCode;

public class ProcedureCodeDAO extends BaseDAO {

	
	public static ProcedureCode getProcedureCode(String code) {
		ProcedureCode procedureCode = null;
		String sql = "SELECT * FROM cpt WHERE code = ?";
		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql)) {
			stmt.setString(1, code);
			ResultSet rs = stmt.executeQuery();
			if (rs.next()) {
				procedureCode = new ProcedureCode(
						rs.getString("code"),
						rs.getString("name"));
			}
		} catch (SQLException e) {
			// TODO catch e
		}
		return procedureCode;
		
	}
	public static List<ProcedureCode> findProcedureCodes(String search, int limit) {
		List<ProcedureCode> procedureCodes = new ArrayList<>();
		String sql = "SELECT";
		if (limit > 0) {
			sql += " TOP "+limit;
		}
		sql += " * FROM cpt "
				+ "WHERE (name LIKE ? OR code LIKE ?) "
				+ "ORDER BY name";
		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql)) {
			search = escapeWildcards(search);
			stmt.setString(1, "%"+search+"%");
			stmt.setString(2, "%"+search+"%");
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				procedureCodes.add(new ProcedureCode(
						rs.getString("code"),
						rs.getString("name")));
			}
		} catch (SQLException e) {
			// TODO catch
		}
		return procedureCodes;
	}

}
