package com.optum.pulsecheck.model;

public class Drug {

	public static final String TYPE_MEDS = "M";
	public static final String TYPE_ALLERGIES = "A";

	private String name;
	private String altName;
	private String ndc;
	private String svc;
	private String hospitalId;
	private String nameId;

	public Drug() {
		
	}
	
	public Drug(String name) {
		this.name = name;
		this.altName = "";
		this.nameId = "";
		this.ndc = "";
		this.svc = "";
		this.hospitalId = ""; 
	}

	public Drug(String name, String ndc, String svc, String hospitalId) {
		this.name = name;
		this.altName = "";
		this.nameId = "";
		this.ndc = ndc;
		this.svc = svc;
		this.hospitalId = hospitalId;
	}
	
	public String getName() {
		return name;
	}

	public void setName(String name) {
		this.name = name;
	}

	public String getAltName() {
		return altName;
	}

	public void setAltName(String altName) {
		this.altName = altName;
	}

	public String getNameId() {
		return nameId;
	}

	public void setNameId(String nameId) {
		this.nameId = nameId;
	}

	public String getNdc() {
		return ndc;
	}

	public void setNdc(String ndc) {
		this.ndc = ndc;
	}

	public String getSvc() {
		return svc;
	}

	public void setSvc(String svc) {
		this.svc = svc;
	}

	public String getHospitalId() {
		return hospitalId;
	}

	public void setHospitalId(String hospitalId) {
		this.hospitalId = hospitalId;
	}

}
