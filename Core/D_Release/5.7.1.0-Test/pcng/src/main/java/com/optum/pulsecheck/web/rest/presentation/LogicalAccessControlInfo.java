package com.optum.pulsecheck.web.rest.presentation;

import java.util.ArrayList;
import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

import com.optum.pulsecheck.api.drfirst.model.Provider;

@XmlRootElement
public class LogicalAccessControlInfo {
  private String validatingNpi;
  private List<Provider> providers;
  private int staffNum;
  private String token;
  private String errorCode;
  private String errorText;

  public LogicalAccessControlInfo() {
    providers = new ArrayList<>();
  }

  public String getValidatingNpi() {
    return validatingNpi;
  }

  public void setValidatingNpi(String validatingNpi) {
    this.validatingNpi = validatingNpi;
  }

  public List<Provider> getProviders() {
    return providers;
  }

  public void setProviders(List<Provider> providers) {
    this.providers = providers;
  }

  public int getStaffNum() {
    return staffNum;
  }

  public void setStaffNum(int staffNum) {
    this.staffNum = staffNum;
  }

  public String getToken() {
    return token;
  }

  public void setToken(String token) {
    this.token = token;
  }

  public String getErrorCode() {
    return errorCode;
  }

  public void setErrorCode(String code) {
    this.errorCode = code;
  }

  public String getErrorText() {
    return errorText;
  }

  public void setErrorText(String text) {
    this.errorText = text;
  }
}