package com.optum.pulsecheck.api.drfirst.model;

public class LACGrantor {
  private String firstName;
  private String lastName;
  private String externalId;

  public LACGrantor() {

  }

  public LACGrantor(String firstName, String lastName, String externalId) {
    setFirstName(firstName);
    setLastName(lastName);
    setExternalId(externalId);
  }

  public String getFirstName() {
    return firstName;
  }

  public void setFirstName(String name) {
    this.firstName = sanitize(name);
  }

  public String getLastName() {
    return lastName;
  }

  public void setLastName(String name) {
    this.lastName = sanitize(name);
  }

  public String getExternalId() {
    return externalId;
  }

  public void setExternalId(String id) {
    this.externalId = id;
  }

  private String sanitize(String junk) {
    final String REGEX_INCLUDE = "[^A-Za-z'-]*";
    return junk.replaceAll(REGEX_INCLUDE, "");
  }
}