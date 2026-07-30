package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ErxDeleteInfo {
  private String ibex;
  private String rcopiaId;
  private String orderNumber;

  public ErxDeleteInfo() {
    this.rcopiaId = "";
    this.orderNumber = "";
  }

  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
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