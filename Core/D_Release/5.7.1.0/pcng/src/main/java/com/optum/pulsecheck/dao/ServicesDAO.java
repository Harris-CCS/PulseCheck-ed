package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;

import javax.ws.rs.core.MultivaluedMap;

import com.optum.pulsecheck.model.Service;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;

public class ServicesDAO extends BaseDAO{
	public static final String NAME_TYPE = "name";
	public static final String CODE_TYPE = "code";
	public static final String STATUS_ACTIVE = "A";
	public static final String SEARCHABLE = "Y";
	public static final String SUPPLY = "S";
	
	public static ArrayList<Service> findServicesByName(Site site, MultivaluedMap<String, String> search) {
		int codeShare = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.SERVICE);
		ArrayList<Service> services = new ArrayList<>();
		int resultLimit = 100;
		if (search.containsKey("resultLimit")) {
			resultLimit = Integer.parseInt(search.getFirst("resultLimit"));
			search.remove("resultLimit");
		}
		String value = null;
		if (search.containsKey("value")) {
			value = search.getFirst("value");
			search.remove("value");
		}

		String sql = "SELECT";
		if (resultLimit > 0) {
			sql += " TOP " + resultLimit;
		}
		sql += " * FROM svc WHERE site = ? AND status = ?  AND face NOT IN (?, ?) AND searchable = ? AND name LIKE ? ORDER BY CHARINDEX(?, name), name";

		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);
			) {
			stmt.setInt(1, codeShare);
			stmt.setString(2, STATUS_ACTIVE);
			stmt.setString(3, SUPPLY);
			stmt.setString(4, "");
			stmt.setString(5, SEARCHABLE);
			stmt.setString(6, "%" + escapeWildcards(value) + "%");
			stmt.setString(7, value);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				services.add(new Service(rs.getInt("svc"),
										 rs.getString("name"),
										 rs.getString("status"),
										 codeShare,
										 rs.getString("face"),
										 rs.getString("code").trim()));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return services;
	}

	public static ArrayList<Service> findServicesByCode(Site site, MultivaluedMap<String, String> search) {
		int codeShare = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.SERVICE);
		ArrayList<Service> services = new ArrayList<>();
		int resultLimit = 100;
		if (search.containsKey("resultLimit")) {
			resultLimit = Integer.parseInt(search.getFirst("resultLimit"));
			search.remove("resultLimit");
		}
		String value = null;
		if (search.containsKey("value")) {
			value = search.getFirst("value");
			search.remove("value");
		}

		String sql = "SELECT";
		if (resultLimit > 0) {
			sql += " TOP " + resultLimit;
		}
		sql += " * FROM svc WHERE site = ? AND status = ?  AND face NOT IN (?, ?) AND searchable = ? AND code LIKE ? ORDER BY CHARINDEX(?, code), code";

		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);
			) {
			stmt.setInt(1, codeShare);
			stmt.setString(2, STATUS_ACTIVE);
			stmt.setString(3, SUPPLY);
			stmt.setString(4, "");
			stmt.setString(5, SEARCHABLE);
			stmt.setString(6, "%" + escapeWildcards(value) + "%");
			stmt.setString(7, value);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				services.add(new Service(rs.getInt("svc"),
										 rs.getString("name"),
										 rs.getString("status"),
										 codeShare,
										 rs.getString("face"),
										 rs.getString("code").trim()));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return services;
	}

	public static ArrayList<Service> findServicesByNameOrCode(Site site, MultivaluedMap<String, String> search) {
		int codeShare = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.SERVICE);
		ArrayList<Service> services = new ArrayList<>();
		int resultLimit = 200;
		if (search.containsKey("resultLimit")) {
			resultLimit = Integer.parseInt(search.getFirst("resultLimit"));
			search.remove("resultLimit");
		}
		String value = null;
		if (search.containsKey("value")) {
			value = search.getFirst("value");
			search.remove("value");
		}

		String sql = "SELECT";
		if (resultLimit > 0) {
			sql += " TOP " + resultLimit;
		}
		sql += " * FROM svc WHERE site = ? AND status = ? AND (name LIKE ? OR code LIKE ?) ORDER BY name";

		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);
			) {
			value = escapeWildcards(value);
			stmt.setInt(1, codeShare);
			stmt.setString(2, STATUS_ACTIVE);
			stmt.setString(3, "%" + value + "%");
			stmt.setString(4, "%" + value + "%");
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				services.add(new Service(rs.getInt("svc"),
										 rs.getString("name"),
										 rs.getString("status"),
										 codeShare,
										 rs.getString("face"),
										 rs.getString("code").trim()));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return services;
	}

}
