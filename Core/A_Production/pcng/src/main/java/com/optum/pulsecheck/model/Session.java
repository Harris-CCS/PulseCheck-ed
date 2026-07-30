package com.optum.pulsecheck.model;

import java.util.concurrent.TimeUnit;

import com.optum.pulsecheck.Utils;

public class Session {
	
	public static final String TYPE_USER = "u";
	public static final String TYPE_PASSWORD_CHANGE = "c";
	public static final String TYPE_SITE = "s";
	
	public static final String STATUS_ACTIVE = "Y";
	public static final String STATUS_ACTIVE_SINGLE = "N";
	public static final String STATUS_INACTIVE = "I";
	
	private String id;
	private String type;
	private String status;
	private int userId;
	private String ipAddress;
	private int timestamp;
	private User user;
	private Site site;
	private boolean admin = false;
	
	public Session(String id, String type, String status, int userId,
			       String ipAddress, int timestamp) {
		this.id = id;
		this.type = type;
		this.status = status;
		this.userId = userId;
		this.ipAddress = ipAddress;
		this.timestamp = timestamp;
	}

	public String getId() {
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

	public int getUserId() {
		return userId;
	}

	public String getIpAddress() {
		return ipAddress;
	}

	public int getTimestamp() {
		return timestamp;
	}
	
	public void updateTimestamp() {
		timestamp = (int) (System.currentTimeMillis() / 1000L);
	}
	
	public User getUser() {
		return user;
	}

	public void setUser(User user) {
		this.user = user;
	}

	public Site getSite() {
		return site;
	}

	public void setSite(Site site) {
		this.site = site;
	}

	public boolean isAdmin() {
		return admin;
	}

	public void setAdmin(boolean admin) {
		this.admin = admin;
	}

	public boolean isValid(String remoteIpAddress, int timeout) {
		int currentTimestamp = (int) (System.currentTimeMillis() / 1000L);
		int idleTime = currentTimestamp - timestamp;
		boolean timedOut = false;
		if (idleTime > TimeUnit.DAYS.toSeconds(1)) {
			timedOut = true;
		}
		else if (!user.getSettings().getTimeout().equals(UserSettings.TIMEOUT_NONE)) {
			timedOut = idleTime > timeout;
		}
		boolean ipValid = status.equals(STATUS_ACTIVE) || ipAddress.equals(remoteIpAddress);
		return ipValid && !timedOut
			   && User.STATUS_ACTIVE.equals(user.getStatus())
			   && !Session.STATUS_INACTIVE.equals(status);
	}

	public static String generateKey() {
		return Utils.crand(32);
	}
}
