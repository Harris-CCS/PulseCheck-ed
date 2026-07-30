package com.optum.pulsecheck.model;

public enum MedicalRecordEntrySubSection {
	
	DIRECT_MESSAGE("DIRECT MESSAGE");
	
	private String title;
	
	MedicalRecordEntrySubSection(String title) {
		this.title = title;
	}

	public String getTitle() {
		return title;
	}
	
}
