package com.optum.pulsecheck.api.drfirst.model;

public class Provider extends Model {
  private String username;
  private String externalId;
  private String officeName;
  private String address1;
  private String address2;
  private String city;
  private String state;
  private String zip;
  private String phone;
  private String fax;

  public Provider () {
    this.username = "";
  }

  public Provider (
    String username,
    String externalId,
    String officeName,
    String address1,
    String address2,
    String city,
    String state,
    String phone,
    String zip,
    String fax
  ) {
    this.username = username;
    this.externalId = externalId;
    this.officeName = officeName;
    this.address1 = address1;
    this.address2 = address2;
    this.city = city;
    this.state = state;
    this.zip = zip;
    this.phone = phone;
    this.fax = fax;
  }

  public String getUsername() {
    return username;
  }
  public void setUsername(String username) {
    this.username = username;
  }

  public String getExternalId() {
    return externalId;
  }
  public void setExternalId(String externalId) {
    this.externalId = externalId;
  }

  public String getOfficeName() {
    return officeName;
  }
  public void setOfficeName(String officeName) {
    this.officeName = officeName;
  }

  public String getAddress1() {
    return address1;
  }
  public void setAddress1(String address1) {
    this.address1 = address1;
  }

  public String getAddress2() {
    return address2;
  }
  public void setAddress2(String address2) {
    this.address2 = address2;
  }

  public String getCity() {
    return city;
  }
  public void setCity(String city) {
    this.city = city;
  }

  public String getState() {
    return state;
  }
  public void setState(String state) {
    this.state = state;
  }

  public String getZip() {
    return zip;
  }
  public void setZip(String zip) {
    this.zip = zip;
  }

  public String getPhone() {
    return phone;
  }
  public void setPhone(String phone) {
    this.phone = phone;
  }

  public String getFax() {
    return fax;
  }
  public void setFax(String fax) {
    this.fax = fax;
  }
}
