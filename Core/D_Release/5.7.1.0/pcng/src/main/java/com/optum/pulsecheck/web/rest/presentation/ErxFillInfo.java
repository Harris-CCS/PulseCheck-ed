package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ErxFillInfo {
  private String ibex;
  private String startDate;
  private String endDate;

  public ErxFillInfo() {
    ibex = "";
    startDate = "";
    endDate = "";
  }
  
  public void setIbex(String ibex) {
    this.ibex = ibex;
  }
  public String getIbex() {
    return ibex;
  }

  public void setStartDate(String startDate) {
    this.startDate = startDate;
  }
  public String getStartDate() {
    return startDate;
  }

  public void setEndDate(String endDate) {
    this.endDate = endDate;
  }
  public String getEndDate() {
    return endDate;
  }

}