package com.optum.pulsecheck.api.drfirst.model;

public class Observation extends Model {
  private String weight;
  private String height;
  private String age;
  private String ageUnits;

  public Observation() {
    
  }

  public String getWeight() {
    return weight;
  }

  public void setWeight(String weight) {
    this.weight = weight;
  }
  
  public String getHeight() {
    return height;
  }

  public void setHeight(String height) {
    this.height = height;
  }
  
  public String getAge() {
    return age;
  }

  public void setAge(String age) {
    this.age = age;
  }
  
  public String getAgeUnits() {
    return ageUnits;
  }

  public void setAgeUnits(String ageUnits) {
    this.ageUnits = ageUnits;
  }
}