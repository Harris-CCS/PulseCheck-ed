package com.optum.pulsecheck.api.drfirst;

import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.api.drfirst.model.Prescription;
import com.optum.pulsecheck.api.drfirst.request.RxRequest;
import com.optum.pulsecheck.api.drfirst.request.Caller;

public class Rx extends Endpoint<RxRequest> {
  private List<Prescription> prescriptions;

  public Rx(Caller caller) {
    super(caller);
    this.prescriptions = new ArrayList<Prescription>();
  }

  public Rx(Caller caller, List<Prescription> prescriptions) {
    super(caller);
    setPrescriptions(prescriptions);
  }

  public List<Prescription> getPrescriptions() {
    return prescriptions;
  }

  public void setPrescriptions(List<Prescription> prescriptions) {
    this.prescriptions = prescriptions;
    this.requests = new ArrayList<>();
    for (Prescription prescription : this.prescriptions) {
      RxRequest request = new RxRequest(caller);
      request.setPrescription(prescription);
      this.requests.add(request);
    }
  }
}