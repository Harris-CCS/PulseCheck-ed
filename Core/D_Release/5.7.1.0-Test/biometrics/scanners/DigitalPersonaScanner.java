package scanners;

import com.digitalpersona.uareu.*;

import imageprocessing.*;

public class DigitalPersonaScanner implements FingerprintScanner {
  private Reader device;
  private CaptureResult captureResult;
  private Reader.ImageProcessing imageProcessing;
  private Reader.Status deviceStatus;
  private com.digitalpersona.uareu.Fid.Format format;

  public DigitalPersonaScanner(Reader device) {
    this.device = device;
    this.imageProcessing = com.digitalpersona.uareu.Reader.ImageProcessing.IMG_PROC_DEFAULT;
    this.format = com.digitalpersona.uareu.Fid.Format.ANSI_381_2004;
  }

  public void open() {
    try {
      device.Open(Reader.Priority.COOPERATIVE);
    } catch (UareUException e) {

    }
  }

  public void capture() {
    try {
      com.digitalpersona.uareu.Reader.CaptureResult result = this.device.Capture(format, imageProcessing, 500, -1);
      captureResult = new imageprocessing.CaptureResult(result);
    } catch (UareUException e) {

    }
  }

  public void close() {
    try {
      device.Close();
    } catch (UareUException e) {

    }
  }

  public boolean getDeviceStatus() {
    try {
      this.deviceStatus = this.device.GetStatus();
      if (this.deviceStatus.status == Reader.ReaderStatus.READY) {
        return true;
      } else {
        return false;
      }
    } catch (UareUException e) {
      return false;
    }
  }

  public CaptureResult getCaptureResult() {
    return captureResult;
  }
}