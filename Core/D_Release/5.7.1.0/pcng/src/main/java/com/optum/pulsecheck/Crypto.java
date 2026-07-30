package com.optum.pulsecheck;

import org.apache.commons.codec.digest.Crypt;

public class Crypto {
  public static String encryptPassword(String original, String salt) {
    return Crypt.crypt(original, salt);
  }
}