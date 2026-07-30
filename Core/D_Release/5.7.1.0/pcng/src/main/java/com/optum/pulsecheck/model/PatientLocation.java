package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class PatientLocation {
	
	private String department;
	private String ward;
	private String bed;

	public PatientLocation(String department, String ward, String bed) {
		this.department = department;
		this.ward = ward;
		this.bed = bed;
	}
	public PatientLocation() {
	}

	public String getDepartment() {
		return department;
	}
	public void setDepartment(String department) {
		this.department = department;
	}
	public String getWard() {
		return ward;
	}
	public void setWard(String ward) {
		this.ward = ward;
	}
	public String getBed() {
		return bed;
	}
	public void setBed(String bed) {
		this.bed = bed;
	}
}
