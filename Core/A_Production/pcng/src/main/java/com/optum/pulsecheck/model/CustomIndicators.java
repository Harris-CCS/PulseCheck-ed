package com.optum.pulsecheck.model;

import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class CustomIndicators {

	public static final String STATUS_ACTIVE = "A";
	public static final String STATUS_INACTIVE = "I";
	
	public static enum History {
		NONE, FULL, SUMMARY, MODIFIED
	}
	
	private int id;
	private int site;
	private String code;
	private String description;
	private String template;
	private String status;
	private String patientDisplay;
	private String indicatorDisplay;
	private String archivePullthru;
	private User modifiedUser;
	private String modifiedDate;
	private User createdUser;
	private String createdDate;
	private List<CustomIndicators> history;
	
	public CustomIndicators() {
	}

	public int getId() {
		return id;
	}

	public void setId(int id) {
		this.id = id;
	}

	public int getSite() {
		return site;
	}

	public void setSite(int site) {
		this.site = site;
	}

	public String getCode() {
		return code.toUpperCase();
	}

	public void setCode(String code) {
		this.code = code;
	}

	public String getDescription() {
		return description;
	}

	public void setDescription(String name) {
		this.description = name;
	}
	
	public String getTemplate() {
		return template;
	}

	public void setTemplate(String template) {
		this.template = template;
	}

	public String getStatus() {
		return status;
	}

	public void setStatus(String status) {
		this.status = status;
	}

	public String getPatientDisplay() {
		return ( patientDisplay == null || patientDisplay.isEmpty() ) ? "N" : patientDisplay;
	}

	public void setPatientDisplay(String patientDisplay) {
		this.patientDisplay = patientDisplay;
	}
	
	public String getIndicatorDisplay() {
		return ( indicatorDisplay == null || indicatorDisplay.isEmpty() ) ? "N" : indicatorDisplay;
	}

	public void setIndicatorDisplay(String indicatorDisplay) {
		this.indicatorDisplay = indicatorDisplay;
	}

	public String getArchivePullthru() {
		return ( archivePullthru == null || archivePullthru.isEmpty() ) ? "N" : archivePullthru;
	}

	public void setArchivePullthru(String archivePullthru) {
		this.archivePullthru = archivePullthru;
	}

	public User getModifiedUser() {
		return modifiedUser;
	}

	public void setModifiedUser(User modifiedUser) {
		this.modifiedUser = modifiedUser;
	}
	
	public String getModifiedDate() {
		return modifiedDate;
	}

	public void setModifiedDate(String modifiedDate) {
		this.modifiedDate = modifiedDate;
	}

	public User getCreatedUser() {
		return createdUser;
	}

	public void setCreatedUser(User createdUser) {
		this.createdUser = createdUser;
	}

	public String getCreatedDate() {
		return createdDate;
	}

	public void setCreatedDate(String createdDate) {
		this.createdDate = createdDate;
	}

	public List<CustomIndicators> getHistory() {
		return history;
	}

	public void setHistory(List<CustomIndicators> history) {
		this.history = history;
	}
	
	
}
