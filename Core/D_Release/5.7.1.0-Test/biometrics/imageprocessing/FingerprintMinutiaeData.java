package com.optum.pulsecheck.api.biometrics.fingerprint.imageprocessing;

import com.digitalpersona.uareu.*;

public class FingerprintMinutiaeData {
  public enum Format {
    ANSI_378_2004,
    ISO_19794_2_2005
  }

  com.digitalpersona.uareu.Fmd fmd;

  public FingerprintMinutiaeData(com.digitalpersona.uareu.Fmd fmd) {
    this.fmd = fmd;
  }

  public com.digitalpersona.uareu.Fmd getFmd() {
    return fmd;
  }

  public byte[] getData() {
    return this.fmd.getData();
  }
}