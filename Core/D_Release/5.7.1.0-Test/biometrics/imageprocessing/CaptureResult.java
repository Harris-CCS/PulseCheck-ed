package imageprocessing;

import com.digitalpersona.uareu.*;

public class CaptureResult {
  Reader.CaptureResult result;
  
  public CaptureResult(com.digitalpersona.uareu.Reader.CaptureResult result) {
    this.result = result;
  }

  public com.digitalpersona.uareu.Fid getImage() {
    return this.result.image;
  }

  public com.digitalpersona.uareu.Reader.CaptureQuality getQuality() {
    return this.result.quality;
  }
}