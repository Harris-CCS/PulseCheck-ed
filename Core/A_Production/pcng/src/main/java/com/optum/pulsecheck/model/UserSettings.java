package com.optum.pulsecheck.model;

public class UserSettings {
	
	public static final String TIMEOUT_ALL = "N";
	public static final String TIMEOUT_NONE = "A";
	public static final String TIMEOUT_EXCEPT_REFRESH = "Y";
	
	private String timeout;

	public UserSettings(String timeout) {
		this.timeout = timeout;
	}

	public String getTimeout() {
		return timeout;
	}

	public void setTimeout(String timeout) {
		this.timeout = timeout;
	}
	
}
