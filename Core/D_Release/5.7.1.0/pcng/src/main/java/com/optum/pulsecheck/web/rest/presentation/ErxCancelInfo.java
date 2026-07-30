package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ErxCancelInfo {
  private String ibex;
  private String userName;
  private String rcopiaId;
  private String orderNumber;
  private String cancelReason;

  public ErxCancelInfo() {
    this.userName = "";
    this.rcopiaId = "";
  }

  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
  }

  public void setUserName(String userName) {
    this.userName = userName;
  }
  public String getUserName() {
    return userName;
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

  public void setCancelReason(String cancelReason) {
    this.cancelReason = cancelReason;
  }
  public String getCancelReason() {
    return cancelReason;
  }
}