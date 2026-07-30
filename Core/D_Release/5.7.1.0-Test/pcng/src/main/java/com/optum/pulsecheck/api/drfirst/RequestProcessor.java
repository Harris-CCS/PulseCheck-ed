package com.optum.pulsecheck.api.drfirst;

import java.util.List;

import com.optum.pulsecheck.api.drfirst.request.Request;

public class RequestProcessor<T extends Request> {
  private List<T> requests;

  public RequestProcessor() {

  }

  public RequestProcessor(List<T> requests) {
    this.requests = requests;
  }

  public List<T> getRequests() {
    return requests;
  }

  public void setRequests(List<T> requests) {
    this.requests = requests;
  }

  public void send() {
    for (T request : requests) {
      request.start();
    }

    for (T request : requests) {
      try {
        request.join();
      } catch (InterruptedException ex) {

      }
    }
  }
}
