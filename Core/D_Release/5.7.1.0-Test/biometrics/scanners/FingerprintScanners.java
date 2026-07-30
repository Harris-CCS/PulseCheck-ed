package scanners;

import java.util.ArrayList;
import java.util.List;

import com.digitalpersona.uareu.*;

public class FingerprintScanners {
  private List<FingerprintScanner> scanners;

  ReaderCollection collection;

  public FingerprintScanners() {
    this.scanners = new ArrayList<>();
  }

  public List<FingerprintScanner> getScanners() {
    scanners.clear();
    scanners.addAll(this.getDigitalPersonaScanners());
    return scanners;
  }

  private List<FingerprintScanner> getDigitalPersonaScanners() {
    List<FingerprintScanner> scanners = new ArrayList<>();

    try {
      collection = UareUGlobal.GetReaderCollection();
      collection.GetReaders();

      for (Reader reader : collection) {
        DigitalPersonaScanner scanner = new DigitalPersonaScanner(reader);
        scanners.add(scanner);
      }
      return scanners;
    } catch (UareUException e) {

    }

    return scanners;
  }
}