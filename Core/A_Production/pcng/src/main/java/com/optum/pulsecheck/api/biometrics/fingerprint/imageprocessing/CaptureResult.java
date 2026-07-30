package com.optum.pulsecheck.api.biometrics.fingerprint.imageprocessing;

import com.digitalpersona.uareu.*;

public class CaptureResult {
  Reader.CaptureResult result;
  
  public CaptureResult(com.digitalpersona.uareu.Reader.CaptureResult result) {
    this.result = result;
  }

  public com.digitalpersona.uareu.Fid getImage() {
    return this.result.image;
  }
}