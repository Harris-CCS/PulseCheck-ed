package com.optum.pulsecheck.web.rest.presentation;

import java.util.ArrayList;
import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

import com.optum.pulsecheck.api.drfirst.model.Prescription;

@XmlRootElement
public class RxList {
  private List<Prescription> prescriptions;

  public RxList() {
    prescriptions = new ArrayList<>();
  }

  public RxList(List<Prescription> prescriptions) {
    this.prescriptions = prescriptions;
  }

  public List<Prescription> getPrescriptions() {
    return prescriptions;
  }

  public void setPrescriptions(List<Prescription> prescriptions) {
    this.prescriptions = prescriptions;
  }
}