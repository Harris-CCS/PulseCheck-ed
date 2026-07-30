package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class Fingerprint {
  private int id;
  private int siteId;
  private int userId;
  private int fingerIndex;
  private String data;

  public Fingerprint() {

  }

  public int getId() {
    return id;
  }

  public void setId(int id) {
    this.id = id;
  }

  public int getSiteId() {
    return siteId;
  }

  public void setSiteId(int id) {
    this.siteId = id;
  }

  public int getUserId() {
    return userId;
  }

  public void setUserId(int userId) {
    this.userId = userId;
  }

  public int getFingerIndex() {
    return fingerIndex;
  }

  public void setFingerIndex(int index) {
    this.fingerIndex = index;
  }

  public String getData() {
    return data;
  }

  public void setData(String data) {
    this.data = data;
  }
}