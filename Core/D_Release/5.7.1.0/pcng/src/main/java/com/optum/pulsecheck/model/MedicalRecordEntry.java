package com.optum.pulsecheck.model;

import java.util.Date;
import java.text.DateFormat;
import java.text.SimpleDateFormat;

public class MedicalRecordEntry {
	
	private MedicalRecordEntryTypeNum typeNum;
	private MedicalRecordEntrySection section;
	private MedicalRecordEntrySubSection subSection;
	private int userId;
	private String entryDateTime;
	private String data;
	
	public MedicalRecordEntry() {
		
	}
	
	public MedicalRecordEntry(MedicalRecordEntryTypeNum typeNum,
			MedicalRecordEntrySection section,
			MedicalRecordEntrySubSection subSection, int userId,
			String entryDateTime, String data) {
		this.typeNum = typeNum;
		this.section = section;
		this.subSection = subSection;
		this.userId = userId;
		if (entryDateTime == null) {
			DateFormat dateFormat = new SimpleDateFormat("yyyyMMddHHmmss");
			Date now = new Date();
			this.entryDateTime = dateFormat.format(now);
		}
		else {
			this.entryDateTime = entryDateTime;
		}
		this.data = data;
	}

	public MedicalRecordEntryTypeNum getTypeNum() {
		return typeNum;
	}

	public void setTypeNum(MedicalRecordEntryTypeNum typeNum) {
		this.typeNum = typeNum;
	}

	public MedicalRecordEntrySection getSection() {
		return section;
	}

	public void setSection(MedicalRecordEntrySection section) {
		this.section = section;
	}

	public MedicalRecordEntrySubSection getSubSection() {
		return subSection;
	}

	public void setSubSection(MedicalRecordEntrySubSection subSection) {
		this.subSection = subSection;
	}

	public int getUserId() {
		return userId;
	}

	public void setUserId(int userId) {
		this.userId = userId;
	}

	public String getEntryDateTime() {
		return entryDateTime;
	}

	public void setEntryDateTime(String entryDateTime) {
		this.entryDateTime = entryDateTime;
	}

	public String getData() {
		return data;
	}

	public void setData(String data) {
		this.data = data;
	}
	
	public String toFileFormat() {
		return getEntryDateTime() + ":"
			   + getUserId() + ":::::::::::|"
			   + getTypeNum().getTypeNum() + "|"
			   + getSection().getTitle() + "|"
			   + getSubSection().getTitle() + "|"
			   + getData();
	}
	
}
