package com.optum.pulsecheck.web.rest.presentation;

import java.util.ArrayList;
import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

import com.optum.pulsecheck.api.drfirst.model.Prescription;

@XmlRootElement
public class ProcessedRxList {
  private List<ProcessedRx> prescriptions;

  public ProcessedRxList() {
    prescriptions = new ArrayList<>();
  }

  public ProcessedRxList(RxList rxList) {
    prescriptions = new ArrayList<>();
    for (Prescription prescription : rxList.getPrescriptions()) {
      ProcessedRx processedRx = new ProcessedRx();
      processedRx.setOrderId(prescription.getOrderId());
      processedRx.setRcopiaId(prescription.getRcopiaId());
      processedRx.setStatus(prescription.getStatus());
      processedRx.setErrorCode(prescription.getErrorCode());
      processedRx.setErrorText(prescription.getErrorText());
      processedRx.setToken(prescription.getToken());
      this.prescriptions.add(processedRx);
    }
  }

  public List<ProcessedRx> getPrescriptions() {
    return prescriptions;
  }

  public void setPrescriptions(List<ProcessedRx> prescriptions) {
    this.prescriptions = prescriptions;
  }
}