package com.optum.pulsecheck.model;

import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class MedsvcCustomStatus {

	public static final String STATUS_ACTIVE = "A";
	public static final String STATUS_INACTIVE = "I";
	
	public static final String TYPE_PURPLE = "P";
	
	public static enum History {
		NONE, FULL, SUMMARY, MODIFIED
	}
	
	private int id;
	private int site;
	private String code;
	private String description;
	private String verbiage;
	private String template;
	private String status;
	private String color;
	private String display;
	private String place;
	private int position;
	private User modifiedUser;
	private String modifiedDate;
	private User createdUser;
	private String createdDate;
	private List<MedsvcCustomStatus> history;
	
	public MedsvcCustomStatus() {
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

	public String getVerbiage() {
		return verbiage;
	}

	public void setVerbiage(String verbiage) {
		this.verbiage = verbiage;
	}

	public String getTemplate() {
		return template;
	}

	public void setTemplate(String template) {
		this.template = template;
	}

	public String getStatus() {
		return status.toUpperCase();
	}

	public void setStatus(String status) {
		this.status = status;
	}

	public String getColor() {
		return color.toUpperCase();
	}

	public void setColor(String type) {
		this.color = type;
	}

	public String getDisplay() {
		return display;
	}

	public void setDisplay(String display) {
		this.display = display;
	}

	public String getPlace() {
		return place;
	}

	public void setPlace(String place) {
		this.place = place;
	}

	public int getPosition() {
		return position;
	}

	public void setPosition(int position) {
		this.position = position;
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

	public List<MedsvcCustomStatus> getHistory() {
		return history;
	}

	public void setHistory(List<MedsvcCustomStatus> history) {
		this.history = history;
	}
	
	
}
