package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;
import java.util.List;

@XmlRootElement
public class PulsecheckCredentials {
  private int site;
  private String username;
  private String password;

  public PulsecheckCredentials() {

  }

  public String getUsername() {
    return username;
  }

  public void setUsername(String username) {
    this.username = username;
  }

  public String getPassword() {
    return password;
  }

  public void setPassword(String password) {
    this.password = password;
  }

  public int getSite() {
    return site;
  }

  public void setSite(int site) {
    this.site = site;
  }
}