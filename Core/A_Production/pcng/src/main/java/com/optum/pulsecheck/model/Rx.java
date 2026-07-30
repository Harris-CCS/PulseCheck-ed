package com.optum.pulsecheck.model;

import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.DrugOrderInfo;

public class Rx {
  private Drug drug;
  private DrugOrderInfo drugOrderInfo;
  private Status status;
  private String response;

  public Rx() {
    status = Status.PENDING;
  }

  public Rx(String name) {
    drug = new Drug(name);
  }

  public Rx(String name, String ndc, String svc, String hospitalId) {
    drug = new Drug(name, ndc, svc, hospitalId);
  }

  public Drug getDrug() {
    return drug;
  }

  public void setDrug(Drug drug) {
    this.drug = drug;
  }

  public DrugOrderInfo getDrugOrderInfo() {
    return drugOrderInfo;
  }

  public void setDrugOrderInfo(DrugOrderInfo drugOrderInfo) {
    this.drugOrderInfo = drugOrderInfo;
  }

  public Status getStatus() {
    return status;
  }

  public void setStatus(Status status) {
    this.status = status;
  }

  public String getResponse() {
    return response;
  }

  public void setResponse(String response) {
    this.response = response;
  }

  public enum Status {
    PENDING,
    OK,
    ERROR
  };
}