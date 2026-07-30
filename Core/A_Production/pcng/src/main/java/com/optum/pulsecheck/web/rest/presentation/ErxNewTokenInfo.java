package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ErxNewTokenInfo {
  private String ibex;
  private String oldToken;
  private String rcopiaId;
  private String orderNumber;

  public ErxNewTokenInfo() {
    this.oldToken = "";
    this.rcopiaId = "";
    this.orderNumber = "";
  }

  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
  }

  public void setOldToken(String oldToken) {
    this.oldToken = oldToken;
  }
  public String getOldToken() {
    return oldToken;
  }

  public void setRcopiaId(String rcopiaId) {
    this.rcopiaId = rcopiaId;
  }
  public String getRcopiaId() {
    return rcopiaId;
  }

  public void setOrderNumber(String orderNumber) {
    this.orderNumber = orderNumber;
  }
  public String getOrderNumber() {
    return orderNumber;
  }
}