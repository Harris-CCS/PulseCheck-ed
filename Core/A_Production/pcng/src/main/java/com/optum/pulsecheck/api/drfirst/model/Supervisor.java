package com.optum.pulsecheck.api.drfirst.model;

public class Supervisor extends Model {
  private String username;
  private String firstName;
  private String lastName;
  private String address1;
  private String address2;
  private String city;
  private String state;
  private String zip;
  private String phone;
  private String fax;
  private String dea;
  private String npi;

  public Supervisor () {
    this.username = "";
  }

  public Supervisor (
    String username,
    String firstName,
    String lastName,
    String address1,
    String address2,
    String city,
    String state,
    String phone,
    String zip,
    String fax,
    String dea,
    String npi
  ) {
    this.username = username;
    this.firstName = firstName;
    this.lastName = lastName;
    this.address1 = address1;
    this.address2 = address2;
    this.city = city;
    this.state = state;
    this.zip = zip;
    this.phone = phone;
    this.fax = fax;
    this.dea = dea;
    this.npi = npi;
  }

  public String getUsername() {
    return username;
  }
  public void setUsername(String username) {
    this.username = username;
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

  public String getDea() {
    return dea;
  }
  public void setDea(String dea) {
    this.dea = dea;
  }

  public String getNpi() {
    return npi;
  }
  public void setNpi(String npi) {
    this.npi = npi;
  }
}
