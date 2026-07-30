package com.optum.pulsecheck.api.biometrics.fingerprint.imageprocessing;

import com.digitalpersona.uareu.*;

public class FingerprintImageData {
  public enum Format {
    ANSI_381_2004,
    ISO_19794_2_2005
  }

  com.digitalpersona.uareu.Fid fid;

  public FingerprintImageData(com.digitalpersona.uareu.Fid fid) {
    this.fid = fid;
  }

  public com.digitalpersona.uareu.Fid getFid() {
    return fid;
  }
}