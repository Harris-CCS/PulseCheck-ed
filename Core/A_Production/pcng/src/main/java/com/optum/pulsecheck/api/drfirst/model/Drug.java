package com.optum.pulsecheck.api.drfirst.model;

public class Drug extends Model {
  private String rcopiaId;
  private String ndc;
  private String fdbId;
  private String brandName;
  private String form;
  private String strength;
  private String drugDescription;
  private Boolean isControlledSubstance;

  public Drug() {
    isControlledSubstance = false;
  }

  public String getRcopiaId() {
    return rcopiaId;
  }

  public void setRcopiaId(String rcopiaId) {
    this.rcopiaId = rcopiaId;
  }

  public String getNdc() {
    return ndc;
  }

  public void setNdc(String ndc) {
    this.ndc = ndc;
  }

  public String getFdbId() {
    return fdbId;
  }

  public void setFdbId(String fdbId) {
    this.fdbId = fdbId;
  }

  public String getBrandName() {
    return brandName;
  }

  public void setBrandName(String brandName) {
    this.brandName = brandName;
  }

  public String getForm() {
    return form;
  }

  public void setForm(String form) {
    this.form = form;
  }

  public String getStrength() {
    return strength;
  }

  public void setStrength(String strength) {
    this.strength = strength;
  }

  public String getDrugDescription() {
    return drugDescription;
  }

  public void setDrugDescription(String drugDescription) {
    this.drugDescription = drugDescription;
  }

  public Boolean getIsControlledSubstance() {
    return isControlledSubstance;
  }

  public void setIsControlledSubstance(Boolean isControlledSubstance) {
    this.isControlledSubstance = isControlledSubstance;
  }
}