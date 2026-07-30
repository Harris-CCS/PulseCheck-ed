package com.optum.pulsecheck.api.drfirst.request;

public class Caller {
  private String apiVersion;
  private String application;
  private String practiceName;
  private String practiceUsername;
  private String station;
  private String vendorName;
  private String vendorPassword;
  private String url;

  public String getApiVersion() {
    return apiVersion;
  }

  public void setApiVersion(String version) {
    this.apiVersion = version;
  }

  public String getApplication() {
    return application;
  }

  public void setApplication(String application) {
    this.application = application;
  }

  public String getPracticeName() {
    return practiceName;
  }

  public void setPracticeName(String practiceName) {
    this.practiceName = practiceName;
  }

  public String getPracticeUsername() {
    return practiceUsername;
  }

  public void setPracticeUsername(String username) {
    this.practiceUsername = username;
  }

  public String getStation() {
    return station;
  }

  public void setStation(String station) {
    this.station = station;
  }

  public String getVendorName() {
    return vendorName;
  }

  public void setVendorName(String vendorName) {
    this.vendorName = vendorName;
  }

  public String getVendorPassword() {
    return vendorPassword;
  }

  public void setVendorPassword(String vendorPassword) {
    this.vendorPassword = vendorPassword;
  }

  public String getUrl() {
    return url;
  }

  public void setUrl(String url) {
    this.url = url;
  }
}