package com.optum.pulsecheck.api.drfirst;

import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.api.drfirst.request.Caller;
import com.optum.pulsecheck.api.drfirst.request.Request;

public class Endpoint<T extends Request> {
  protected List<T> requests;
  protected Caller caller;

  public Endpoint(Caller caller) {
    this.caller = caller;
    requests = new ArrayList<T>(); 
  }

  public List<T> getRequests() {
    return requests;
  }

  public void submit() {
    try {
      RequestProcessor processor = new RequestProcessor(requests);
      processor.send();
    } catch (Exception ex) {

    }
  } 
}