package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class Site {
	private int id;
	private String name;
	private String status;
	private String root;
	private SiteOptions options;
	private SiteCodeShare codeShare;
	private SiteSettings settings;
	// Erx settings
	private String erxUrl;
	private String erxUploadUrl;
	private String erxEngineUrl;
	private String erxUIUrl;
	private String erxApiVersion;
	private String erxApplicationName;
	private String erxPracticeName;
	private String erxPracticeUsername;
	private String erxVendorName;
	private String erxVendorPassword;
	private String erxStation;

	public Site(int id, String name, String status, String root) {
		this.id = id;
		this.name = name;
		this.status = status;
		this.root = root;
	}
	public Site() {
		
	}
	public int getId() {
		return id;
	}
	public void setId(int id) {
		this.id = id;
	}
	public String getName() {
		return name;
	}
	public void setName(String name) {
		this.name = name;
	}
	public String getStatus() {
		return status;
	}
	public void setStatus(String status) {
		this.status = status;
	}
	public String getRoot() {
		return root;
	}
	public void setRoot(String root) {
		this.root = root;
	}

	public String getErxUrl() {
		return erxUrl;
	}
	public void setErxUrl(String erxUrl) {
		this.erxUrl = erxUrl;
	}
  
	public String getErxUploadUrl() {
		return erxUploadUrl;
	}
	public void setErxUploadUrl(String erxUploadUrl) {
		this.erxUploadUrl = erxUploadUrl;
	}
  
	public String getErxEngineUrl() {
		return erxEngineUrl;
	}
	public void setErxEngineUrl(String erxEngineUrl) {
		this.erxEngineUrl = erxEngineUrl;
	}
  
	public String getErxUIUrl() {
		return erxUIUrl;
	}
	public void setErxUIUrl(String url) {
		this.erxUIUrl = url;
	}
  
	public String getErxApiVersion() {
		return erxApiVersion;
	}
	public void setErxApiVersion(String version) {
		this.erxApiVersion = version;
	}
	public String getErxApplicationName() {
		return erxApplicationName;
	}
	public void setErxApplicationName(String name) {
		this.erxApplicationName = name;
	}
	public String getErxPracticeName() {
		return erxPracticeName;
	}
	public void setErxPracticeName(String name) {
		this.erxPracticeName = name;
	}
	public String getErxPracticeUsername() {
		return erxPracticeUsername;
	}
	public void setErxPracticeUsername(String username) {
		this.erxPracticeUsername = username;
	}
	public String getErxVendorName() {
		return erxVendorName;
	}
	public void setErxVendorName(String name) {
		this.erxVendorName = name;
	}
	public String getErxVendorPassword() {
		return erxVendorPassword;
	}
	public void setErxVendorPassword(String password) {
		this.erxVendorPassword = password;
	}
	public String getErxStation() {
		return erxStation;
	}
	public void setErxStation(String station) {
		this.erxStation = station;
	}

	public SiteOptions getOptions() {
		return options;
	}
	public void setOptions(SiteOptions options) {
		this.options = options;
	}
	public SiteCodeShare getCodeShare() {
		return codeShare;
	}
	public void setCodeShare(SiteCodeShare codeShare) {
		this.codeShare = codeShare;
	}
	public SiteSettings getSettings() {
		return settings;
	}
	public void setSettings(SiteSettings settings) {
		this.settings = settings;
	}
	
}
