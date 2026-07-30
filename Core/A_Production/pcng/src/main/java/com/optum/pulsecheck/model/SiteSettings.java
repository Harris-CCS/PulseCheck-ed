package com.optum.pulsecheck.model;

public class SiteSettings {
	
	private int timeout;

	public SiteSettings() {
		
	}

	public SiteSettings(int timeout) {
		this.timeout = timeout;
	}

	public int getTimeout() {
		return timeout;
	}

	public void setTimeout(int timeout) {
		this.timeout = timeout;
	}
	
}
