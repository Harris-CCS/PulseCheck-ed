package com.optum.pulsecheck;

import java.util.HashMap;
import java.util.Map;
import java.util.Random;

public class Utils {
  public static String crand(int numChars) {
    String key = "";
    Random random = new Random();

    if (numChars > 1) {
      for (int idx = 0; idx <= (numChars / 2) - 1; ++idx) {
        int tmpNum = random.nextInt(255);
        key += Integer.toHexString(tmpNum);
      }
    }

    return key;
  }

  public static <V, K> Map<V, K> invertMap(Map<K, V> map) {
    Map<V, K> invertedMap = new HashMap<>();
    for(Map.Entry<K, V> entry : map.entrySet()){
        invertedMap.put(entry.getValue(), entry.getKey());
    }
    return invertedMap;
  }
}