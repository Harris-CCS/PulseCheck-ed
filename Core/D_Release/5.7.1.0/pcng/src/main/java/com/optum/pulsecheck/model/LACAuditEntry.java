package com.optum.pulsecheck.model;

import java.util.Date;

import javax.xml.bind.annotation.XmlRootElement;

import com.optum.pulsecheck.model.User;

@XmlRootElement
public class LACAuditEntry {
  private User user;
  private Date eventTime;
  private int site;
  private int staffNum;
  private String validatingNpi;
  private String rcopiaUsername;

  public LACAuditEntry() {

  }

  public User getUser() {
    return user;
  }

  public void setUser(User user) {
    this.user = user;
  }

  public Date getEventTime() {
    return eventTime;
  }

  public void setEventTime(Date eventTime) {
    this.eventTime = eventTime;
  }

  public int getSite() {
    return site;
  }

  public void setSite(int site) {
    this.site = site;
  }

  public int getStaffNum() {
    return staffNum;
  }

  public void setStaffNum(int staffNum) {
    this.staffNum = staffNum;
  }

  public String getValidatingNpi() {
    return validatingNpi;
  }

  public void setValidatingNpi(String npi) {
    this.validatingNpi = npi;
  }

  public String getRcopiaUsername() {
    return rcopiaUsername;
  }

  public void setRcopiaUsername(String rcopiaUsername) {
    this.rcopiaUsername = rcopiaUsername;
  }
}