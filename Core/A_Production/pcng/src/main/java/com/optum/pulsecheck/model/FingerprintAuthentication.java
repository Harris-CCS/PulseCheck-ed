package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class FingerprintAuthentication {
  private int site;
  private int userId;
  private String fmd;

  public FingerprintAuthentication() {

  }

  public int getSite() {
    return site;
  }

  public void setSite(int site) {
    this.site = site;
  }

  public int getUserId() {
    return userId;
  }

  public void setUserId(int id) {
    this.userId = id;
  }

  public String getFmd() {
    return fmd;
  }

  public void setFmd(String fmd) {
    this.fmd = fmd;
  }
}