package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.Contact;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;

public class AddressBookDAO extends BaseDAO {
	
	public static List<Contact> findContactsByName(Site site, String name, int resultLimit, boolean requireDirectAddress) {
		List<Contact> contacts = new ArrayList<>();
		String first = null;
		name = name.replaceAll("\\s+", " ").trim();
		name = name.replaceAll("\\s*,\\s*", ",");
		String[] names = name.split("[,\\s]", 2);
		if (names.length == 2) {
			name = names[0];
			first = names[1];
		}
		String sql = "SELECT";
		if (resultLimit > 0) {
			sql = sql + " TOP " + resultLimit;
		}
		sql = sql + " * FROM fax WHERE site = ? AND status = ? AND last LIKE ?";
		if (first != null) {
			sql += " AND first LIKE ?";		
		}
		if (requireDirectAddress) {
			sql = sql + " AND LEN(direct_address) > 0";
		}
		sql = sql + " ORDER BY last,first";
		try (Connection conn = getConnection();
		     PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.ADDRESS_BOOK));
			stmt.setString(2, "A");
			stmt.setString(3, name + "%");
			if (first != null) {
				stmt.setString(4, first + "%");
			}
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				contacts.add(
				    new Contact(
							        rs.getInt("num"),
							        rs.getInt("site"),
							        rs.getString("status"),
							        rs.getString("first"),
							        rs.getString("last"),
							        rs.getString("addr1"),
							        rs.getString("addr2"),
							        rs.getString("addr3"),
							        rs.getString("city"),
							        rs.getString("state"),
							        rs.getString("zip"),
							        rs.getString("phone"),
							        rs.getString("fax"),
							        rs.getString("email"),
							        rs.getString("direct_address")
				                )
				            );
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return contacts;
	}
	
}
