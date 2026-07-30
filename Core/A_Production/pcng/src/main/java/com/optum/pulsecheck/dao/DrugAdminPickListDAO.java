package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import javax.ws.rs.core.MultivaluedMap;

import com.optum.pulsecheck.model.DrugAdmin;
import com.optum.pulsecheck.model.DrugAdminCategory;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;
import com.optum.pulsecheck.model.SiteOptions;

public class DrugAdminPickListDAO extends BaseDAO {

	public static List<DrugAdminCategory> findDrugsByCategory(String cat, String drugDB, int resultLimit) {
		List<DrugAdminCategory> drugs = new ArrayList<>();
		String sql = "EXECUTE dbo.pc_allergy_picklist_admin_category_add_search @limit=?,@drug_db=?,@category=?";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
		  
			stmt.setInt(1, resultLimit);
			stmt.setString(2, drugDB);
			stmt.setString(3, cat);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				DrugAdminCategory drug = new DrugAdminCategory(rs.getString("name"), rs.getString("cat"), rs.getString("class"));
				drugs.add(drug);
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return drugs;
	}

	public static List<DrugAdmin> findDrugsByNameOrNDC(Site site, int resultLimit, MultivaluedMap<String, String> search) {
		List<DrugAdmin> drugs = new ArrayList<>();
		String name = null;
		String ndc = null;
		String op = null;
		String sql = null;
		int codeShareSiteId = 1;
		String drugDB = null;
		if (search.containsKey("op")) {
			op = search.getFirst("op");
			search.remove("op");
		}
		if (search.containsKey("name")) {
			name = search.getFirst("name");
			search.remove("name");
		}
		else if (search.containsKey("ndc")) {
			ndc = search.getFirst("ndc");
			search.remove("ndc");
		}
		else {
			return drugs;
		}
		if (op.equals(DrugAdmin.OP_FIND)) {
			codeShareSiteId = site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.CURRENT_MEDS_PICK_LIST);
			sql = "EXECUTE dbo.pc_current_meds_picklist_admin_search @limit=?,@site=?,";
		}
		else if (op.equals(DrugAdmin.OP_ADD)) {
			drugDB = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);
			sql = "EXECUTE dbo.pc_current_meds_picklist_admin_add_search @limit=?,@drug_db=?,";
		}
		else {
			return drugs;
		}
		if (name != null) {
			sql += "@med_name=?";
		}
		else {
			sql += "@ndc=?";
		}   
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {

			stmt.setInt(1, resultLimit);
			if (op.equals(DrugAdmin.OP_FIND)) {
			  stmt.setInt(2, codeShareSiteId);
			}
			else {
				stmt.setString(2, drugDB);
			}
			if (name != null) {
				stmt.setString(3, name);
			}
			else {
				stmt.setString(3, ndc);
			}
			ResultSet rs = stmt.executeQuery();
			String brand = null;
			while (rs.next()) {
				if (op.equals(DrugAdmin.OP_FIND)) {
					brand = rs.getString("med_name");
				}
				else {
					brand = rs.getString("brand_name");
				}
				DrugAdmin drug = new DrugAdmin(brand,
				                               "",
				                               rs.getString("ndc"),
				                               "", "", "", "", ""
				                               );
				drugs.add(drug);
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return drugs;
	}	
}