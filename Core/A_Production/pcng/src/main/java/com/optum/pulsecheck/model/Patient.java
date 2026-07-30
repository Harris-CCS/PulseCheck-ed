package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class Patient {
  
	private String id;
	private int siteId;
	private String medrec;
	private String personId;
	private String firstName;
	private String middleName;
	private String lastName;
	private String suffix;
	private PatientLocation location;

    public Patient(String id, int siteId, String medrec, String personId,
	        String firstName, String middleName, String lastName,
	        String suffix) {

		this.id = id;
		this.siteId = siteId;
		this.medrec = medrec;
		this.personId = personId;
		this.firstName = firstName;
		this.middleName = middleName;
		this.lastName = lastName;
		this.suffix = suffix;
	}
  
	public Patient() {
	}
	
	public String getId() {
		return id;
	}
	public void setId(String id) {
		this.id = id;
	}
	public int getSiteId() {
		return siteId;
	}
	public void setSiteId(int siteId) {
		this.siteId = siteId;
	}
	public String getMedrec() {
		return medrec;
	}
	public void setMedrec(String medrec) {
		this.medrec = medrec;
	}
	public String getPersonId() {
		return personId;
	}
	public void setPersonId(String personId) {
		this.personId = personId;
	}
	public String getFirstName() {
		return firstName;
	}
	public void setFirstName(String firstName) {
		this.firstName = firstName;
	}
	public String getMiddleName() {
		return middleName;
	}
	public void setMiddleName(String middleName) {
		this.middleName = middleName;
	}
	public String getLastName() {
		return lastName;
	}
	public void setLastName(String lastName) {
		this.lastName = lastName;
	}
	public String getSuffix() {
		return suffix;
	}
	public void setSuffix(String suffix) {
		this.suffix = suffix;
	}
	public PatientLocation getLocation() {
		return location;
	}
	public void setLocation(PatientLocation location) {
		this.location = location;
	}	
}
