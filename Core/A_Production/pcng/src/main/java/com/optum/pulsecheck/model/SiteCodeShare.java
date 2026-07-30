package com.optum.pulsecheck.model;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class SiteCodeShare {
	public static enum CodeShares {
		COMPLAINT              ("complaint"),
		SERVICE                ("service"),
		ALLERGY_PICK_LIST      ("alg_pick_list"),
		CURRENT_MEDS_PICK_LIST ("current_meds_pick_list"),
		FORMULARY              ("frm"),
		ADDRESS_BOOK           ("fax"),
		VITAL_SIGNS            ("vs"),
		MEDSVC_CUSTOM_STATUS   ("medsvc_custom_status"),
		CUSTOM_INDICATORS      ("custom_indicators"),
		MED_INDICATION         ("med_indication"),
		DUR_OVERRIDE           ("duration_override"),
		RACE                   ("race"),
		ETHNICITY              ("ethnicity"),
		GENDER_IDENTITY        ("gender_identity"),
		SEXUAL_ORIENTATION     ("sexual_orientation");
		
		private final String field;
		private CodeShares(String s) {
			field = s;
		}
		public String toString() {
			return field;
		}
		public static List<String> fields() {
			List<String> fields = new ArrayList<>();
			for (CodeShares code: CodeShares.values()) {
				fields.add(code.toString());
			}
			return fields;
		}
	}
	
	private int siteId;
	private Map<CodeShares, Integer> codeShares = new HashMap<>();

	public SiteCodeShare() {
		
	}
	
	public SiteCodeShare(int siteId) {
		this.siteId = siteId;
	}

	public SiteCodeShare(int siteId, Map<String, Integer> codeShares) {
		this.siteId = siteId;
		this.setCodeShares(codeShares);
	}
	
	public void setCodeShares(Map<String, Integer> codeShares) {
		for (CodeShares code : CodeShares.values()) {
			if (codeShares.containsKey(code.toString())) {
				this.codeShares.put(code, codeShares.get(code.toString()));
			}
		}
	}
	
	public int getCodeShareSiteId(CodeShares code) {
		int id = this.siteId;
		if (this.codeShares.containsKey(code)) {
			id = this.codeShares.get(code);
		}
		return id;
	}
	
}
