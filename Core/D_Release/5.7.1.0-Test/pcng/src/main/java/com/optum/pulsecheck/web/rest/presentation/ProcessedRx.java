package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ProcessedRx {
  private String ibex;
  private String orderId;
  private String rcopiaId;
  private String status;
  private String errorCode;
  private String errorText;
  private String token;

  public ProcessedRx() {

  }

  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
  }

  public String getOrderId() {
    return orderId;
  }

  public void setOrderId(String id) {
    this.orderId = id;
  }

  public String getRcopiaId() {
    return rcopiaId;
  }

  public void setRcopiaId(String id) {
    this.rcopiaId = id;
  }

  public String getStatus() {
    return status;
  }

  public void setStatus(String status) {
    this.status = status;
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

  public String getToken() {
    return token;
  }

  public void setToken(String token) {
    this.token = token;
  }
}