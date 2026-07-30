package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import com.optum.pulsecheck.model.*;

public class DiagnosisCodeDAO extends BaseDAO {
	
	private static final Map<DiagnosisCode.Type, Integer> codeTypeToSystem;
	private static final Map<Integer, DiagnosisCode.Type> codeSystemToType;
	
	static {
		codeTypeToSystem = new HashMap<>();
		codeTypeToSystem.put(DiagnosisCode.Type.ICD9, 1);
		codeTypeToSystem.put(DiagnosisCode.Type.ICD10, 2);
		codeTypeToSystem.put(DiagnosisCode.Type.SNOMED, 3);
		codeTypeToSystem.put(DiagnosisCode.Type.ICD10_CANADIAN, 7);
        codeTypeToSystem.put(DiagnosisCode.Type.CUSTOM_DIAGNOSIS, 21);
		codeSystemToType = new HashMap<>();
		for (DiagnosisCode.Type codeType : codeTypeToSystem.keySet()) {
			codeSystemToType.put(codeTypeToSystem.get(codeType), codeType);
		}
	}
	
	public static List<DiagnosisCode> findDiagnosisCodes(String searchString, List<DiagnosisCode.Type> codeTypes, int resultLimit) {
		List<DiagnosisCode> codes = new ArrayList<>();
		String sql = "SELECT";
		if (resultLimit > 0) {
			sql = sql + " TOP " + resultLimit;
		}
		sql = sql + " code, name, code_system FROM icd WHERE (code LIKE ? OR name LIKE ?) AND status <> 'I'";
		String inClause = "";
		for (int i = 0; i < codeTypes.size(); i++) {
			inClause = inClause + (inClause.length() > 0 ? ", ?" : "?");
		}
		sql = sql + " AND code_system IN (" + inClause + ")";
		sql = sql + " ORDER BY name";
		try (Connection conn = getConnection();
			 PreparedStatement stmt = conn.prepareStatement(sql);) {
			int parameterCount = 1;
			searchString = escapeWildcards(searchString);
			stmt.setString(parameterCount++, "%" + searchString + "%");
			stmt.setString(parameterCount++, "%" + searchString + "%");
			for (DiagnosisCode.Type codeType : codeTypes) {
				stmt.setInt(parameterCount++, codeTypeToSystem.get(codeType));
			}
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				codes.add(new DiagnosisCode(rs.getString("code"),
						                    rs.getString("name"),
						                    codeSystemToType.get(rs.getInt("code_system"))));
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return codes;
	}
}
