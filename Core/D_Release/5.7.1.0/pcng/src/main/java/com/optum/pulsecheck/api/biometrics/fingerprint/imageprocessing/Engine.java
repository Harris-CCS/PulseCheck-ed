package com.optum.pulsecheck.api.biometrics.fingerprint.imageprocessing;

import java.util.List;

import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.dao.UserDAO;

import org.apache.commons.codec.binary.Base64;
import org.apache.commons.codec.binary.Hex;

import com.digitalpersona.uareu.*;

public class Engine {
  com.digitalpersona.uareu.Engine engine;

  public Engine() {
    this.engine = UareUGlobal.GetEngine();
  }

  public FingerprintMinutiaeData createFmd(com.digitalpersona.uareu.Fid fid) {
    try {
      com.digitalpersona.uareu.Fmd fmd = engine.CreateFmd(fid, com.digitalpersona.uareu.Fmd.Format.ANSI_378_2004);
      return new FingerprintMinutiaeData(fmd);
    } catch (Exception e) {
      e.printStackTrace();
    }
    return null;
  }

  public FingerprintMinutiaeData importFmd(String data) {
    try {
      byte[] converted = Hex.decodeHex(data.toCharArray());
      com.digitalpersona.uareu.Importer importer = com.digitalpersona.uareu.UareUGlobal.GetImporter();
      com.digitalpersona.uareu.Fmd fmd = importer.ImportFmd(converted, com.digitalpersona.uareu.Fmd.Format.ANSI_378_2004, com.digitalpersona.uareu.Fmd.Format.ANSI_378_2004);
      return new FingerprintMinutiaeData(fmd);
    } catch (Exception e) {
      e.printStackTrace();
    }
    return null;
  }

  public int compare(FingerprintMinutiaeData fmd1, FingerprintMinutiaeData fmd2) {
    try {
      return engine.Compare(fmd1.getFmd(), 0, fmd2.getFmd(), 0);
    } catch (Exception e) {
      e.printStackTrace();
    }
    return -1;
  }

  public boolean validate(FingerprintMinutiaeData fmd1, FingerprintMinutiaeData fmd2) {
    try {
      int falseMatchRate = compare(fmd1, fmd2);
      int targetFalseMatchRate = com.digitalpersona.uareu.Engine.PROBABILITY_ONE / 100000;
      return falseMatchRate < targetFalseMatchRate;
    } catch (Exception e) {
      return false;
    }
  }

  public int identify(FingerprintMinutiaeData fmd, int viewIndex, FingerprintMinutiaeData[] fmds) {
    try {
      com.digitalpersona.uareu.Fmd loginFmd = fmd.getFmd();
      int thresholdScore = com.digitalpersona.uareu.Engine.PROBABILITY_ONE / 100000;
      int numCandidatesRequested = 1;
      com.digitalpersona.uareu.Fmd[] dpFmdArray = new com.digitalpersona.uareu.Fmd[fmds.length];
      for (int i = 0; i < fmds.length; i++) {
        dpFmdArray[i] = fmds[i].getFmd();
      }
      com.digitalpersona.uareu.Engine.Candidate[] candidates = engine.Identify(loginFmd, viewIndex, dpFmdArray, thresholdScore, numCandidatesRequested);
      int fmdIndex = -1;
      if (candidates.length > 0) {
        fmdIndex = candidates[0].fmd_index;
      }
      return fmdIndex;
    } catch (Exception e) {
      e.printStackTrace();
    }
    return -1;
  }
}