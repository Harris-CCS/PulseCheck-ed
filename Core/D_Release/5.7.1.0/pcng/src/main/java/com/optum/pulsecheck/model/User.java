package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;
import javax.xml.bind.annotation.XmlTransient;

@XmlRootElement
public class User {	
	
	public static final String TYPE_PHYSICIAN = "D";
	public static final String TYPE_NURSE = "N";
	public static final String TYPE_ASSOCIATE = "S";
	public static final String TYPE_ADMINISTRATOR = "A";
	public static final String TYPE_ORDERING_PHYSICIAN = "O";
	
	public static final String STATUS_ACTIVE = "A";
	public static final String STATUS_INACTIVE = "I";
	
	private int siteId;
	private int id;
	private String type;
	private String status;
	private String initials;
	private String firstName;
	private String lastName;
	private UserSettings settings;
	private UserPermissions permissions;
	private String directAddress;
	private String password;
	
	public User(int siteId, int id, String type, String status, 
			    String initials, String firstName, String lastName) {
		this.siteId = siteId;
		this.id = id;
		this.type = type;
		this.status = status;
		this.initials = initials;
		this.firstName = firstName;
		this.lastName = lastName;
	}
	
	public User() {
		
	}
	
	public int getSiteId() {
		return siteId;
	}

	public int getId() {
		return id;
	}

	public String getType() {
		return type;
	}

	public String getStatus() {
		return status;
	}

	public void setStatus(String status) {
		this.status = status;
	}

	public String getInitials() {
		return initials;
	}

	public void setInitials(String initials) {
		this.initials = initials;
	}

	public String getFirstName() {
		return firstName;
	}

	public void setFirstName(String firstName) {
		this.firstName = firstName;
	}

	public String getLastName() {
		return lastName;
	}

	public void setLastName(String lastName) {
		this.lastName = lastName;
	}

	public String getFullName() {
		return lastName + ", " + firstName;
    }

	@XmlTransient
	public UserSettings getSettings() {
		return settings;
	}

	public void setSettings(UserSettings settings) {
		this.settings = settings;
	}

	@XmlTransient
	public UserPermissions getPermissions() {
		return permissions;
	}

	public void setPermissions(UserPermissions permissions) {
		this.permissions = permissions;
	}

	public String getDirectAddress() {
		return directAddress;
	}

	public void setDirectAddress(String directAddress) {
		this.directAddress = directAddress;
	}

	public String getPassword() {
		return password;
	}

	public void setPassword(String password) {
		this.password = password;
	}
	
}
