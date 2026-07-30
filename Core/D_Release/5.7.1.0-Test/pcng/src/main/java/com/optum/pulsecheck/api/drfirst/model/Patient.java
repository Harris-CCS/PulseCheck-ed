package com.optum.pulsecheck.api.drfirst.model;

public class Patient extends Model {
  private String rcopiaId;
  private String insurance;

  public Patient() {
    
  }

  public String getRcopiaId() {
    return rcopiaId;
  }

  public void setRcopiaId(String rcopiaId) {
    this.rcopiaId = rcopiaId;
  }
  
  public String getInsurance() {
    return insurance;
  }

  public void setInsurance(String insurance) {
    this.insurance = insurance;
  }
}