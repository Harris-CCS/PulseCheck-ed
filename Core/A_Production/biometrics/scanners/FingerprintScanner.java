package scanners;

public interface FingerprintScanner {
  void open();
  void capture();
  void close();
}