package com.optum.pulsecheck.model;

public enum MedicalRecordEntryTypeNum {
	
	DIRECT_MESSAGE(240);
	
	private int typeNum;

	MedicalRecordEntryTypeNum(int typeNum) {
		this.typeNum = typeNum;
	}

	public int getTypeNum() {
		return typeNum;
	}
	
}
