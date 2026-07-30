package com.optum.pulsecheck.model;

public enum MedicalRecordEntrySection {
	
	ADMIN("ADMIN");
	
	private String title;
	
	MedicalRecordEntrySection(String title) {
		this.title = title;
	}

	public String getTitle() {
		return title;
	}
	
}
