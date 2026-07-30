package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import javax.ws.rs.core.MultivaluedMap;

import com.optum.pulsecheck.model.Patient;
import com.optum.pulsecheck.model.PatientLocation;

public class PatientDAO extends BaseDAO{
	
	public static final List<String> SEARCHABLE_FIELDS = Arrays.asList(
		"medrec",
		"person"
	);
	
	public static Patient getPatientById(int siteId, String id) {
		Patient patient = getPatientById(siteId, id, false);
		if (patient == null) {
			patient = getPatientById(siteId, id, true);
		}
		return patient;
	}

	public static Patient getPatientById(int siteId, String id, boolean archived) {
		Patient patient = null;
		try {
			String table = archived ? "hst" : "pat";
			Connection conn = getConnection();
			String sql = "SELECT * FROM " + table + " WHERE site = ? AND ibex = ?";
			PreparedStatement stmt = conn.prepareStatement(sql);
			stmt.setInt(1, siteId);
			stmt.setString(2, id);
			ResultSet rs = stmt.executeQuery();
			if (rs.next()) {
				patient = createPatient(rs, archived);
			}
			conn.close();
		} catch (SQLException e) {
			// TODO catch SQLException
			e.printStackTrace();
		}
		return patient;
	}
	
	public static List<Patient> getPatients(int siteId, MultivaluedMap<String, String> search) {
		List<Patient> patients = new ArrayList<>();
		String status = "active";
        if (search.containsKey("status")) {
            status = search.getFirst("status");
            search.remove("status");
        }
        if (status == "active" || status == "both") {
			patients.addAll(getPatients(siteId, search, false));
		}
        if (status == "archive" || status == "both") {
			patients.addAll(getPatients(siteId, search, true));
		}
		
		return patients;
	}

    public static List<Patient> getPatients(int siteId, MultivaluedMap<String, String> search, boolean archived) {    
		List<Patient> patients = new ArrayList<>();
		String table = archived ? "hst" : "pat";
		String sql = "SELECT * FROM " + table + " WHERE site = ?";
		for (String field : SEARCHABLE_FIELDS) {
			if (search.containsKey(field)) {
				String value = search.getFirst(field);
				if (value != null) {
					sql += " AND " + field + " = ?";
				}
			}
			// TODO Handle multiple values
		}

		try (
				Connection conn = getConnection();
				PreparedStatement stmt = conn.prepareStatement(sql);) {

			int i = 1;
			stmt.setInt(i++, siteId);
			for (String field : SEARCHABLE_FIELDS) {
				if (search.containsKey(field)) {
					String value = search.getFirst(field);
					if (value != null) {
						// TODO Handle other data types
                                                value.trim();
  						stmt.setString(i++, value);
					}
				}
			}
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				patients.add(createPatient(rs, archived));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return patients;
	}
	
	private static Patient createPatient(ResultSet patientData, boolean archived) {
	  Patient patient = null;
		try {
			patient = new Patient(
					patientData.getString("ibex"),
					patientData.getInt("site"),
					patientData.getString("medrec"),
					patientData.getString("person"),
					patientData.getString("fname").trim(),
                                        patientData.getString("mname").trim(),
					patientData.getString("lname").trim(),
					patientData.getString("suffix").trim());
			if (!archived) {
	  		PatientLocation patLocation = new PatientLocation();
	  		try {
					patLocation.setDepartment(patientData.getString("dept").trim());
				} catch (Exception e) {
					e.printStackTrace();
				}
				try {
					patLocation.setWard(patientData.getString("ward").trim());
				} catch (Exception e) {
					e.printStackTrace();
				}
				try {
					patLocation.setBed(patientData.getString("bed").trim());
				} catch (Exception e) {
					e.printStackTrace();
				}
				patient.setLocation(patLocation);
			}
		} catch (Exception e) {
			e.printStackTrace();
		}
		
		return patient;
	}

}
