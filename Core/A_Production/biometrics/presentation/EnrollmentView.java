package presentation;

import java.awt.*;
import java.awt.event.*;
import java.io.ByteArrayOutputStream;
import java.awt.image.BufferedImage;
import javax.swing.*;
import javax.imageio.ImageIO;

import org.apache.commons.codec.binary.Base64;
import org.apache.commons.codec.binary.Hex;

import scanners.*;
import imageprocessing.CaptureResult;
import imageprocessing.ImageRenderer;

import com.digitalpersona.uareu.*;

import netscape.javascript.JSObject;

public class EnrollmentView extends Container implements ActionListener {
  private final int width = 252;
  private final int height = 390;

  private ImageRenderer _renderer;

  private FingerprintScanners scanners;
  private FingerprintScanner scanner;
  private boolean _doScan;

  private JPanel _panel;
  private JSObject _window;

  public EnrollmentView(JSObject window) {
    this._window = window;
    this._renderer = new ImageRenderer();

    initUI();

    scanners = new FingerprintScanners();
    scanner = scanners.getScanners().get(0);
    scanner.open();

    Engine engine = UareUGlobal.GetEngine();

    _doScan = true;
    while (_doScan = true) {
      boolean status = ((DigitalPersonaScanner)scanner).getDeviceStatus();
      if (status) {
        _window.call("setStatus", new Object[] { "Ready to scan." });
        _window.call("setImageSrc", new Object[] { });
        try {
          boolean startedEnrollment = false;
          EnrollmentCallback callback = new EnrollmentCallback(scanner, engine, _renderer, startedEnrollment);
          Fmd fmd = engine.CreateEnrollmentFmd(Fmd.Format.ANSI_378_2004, callback);

          CaptureResult result = callback.getCaptureResult();

          String fmdHex = Hex.encodeHexString(fmd.getData());
          String imageBase64 = Base64.encodeBase64String(result.getImage().getViews()[0].getImageData());

          BufferedImage tmp = _renderer.getImageFromFid(result.getImage());
          BufferedImage success = _renderer.greenMonochrome(tmp);
          BufferedImage failure = _renderer.redMonochrome(tmp);

          ByteArrayOutputStream bytesOut = new ByteArrayOutputStream();
          ImageIO.write(tmp, "PNG", bytesOut);
          byte[] bytes = bytesOut.toByteArray();

          ByteArrayOutputStream successOut = new ByteArrayOutputStream();
          ImageIO.write(success, "PNG", successOut);
          byte[] successBytes = successOut.toByteArray();

          ByteArrayOutputStream failureOut = new ByteArrayOutputStream();
          ImageIO.write(failure, "PNG", failureOut);
          byte[] failureBytes = failureOut.toByteArray();

          String src = "data:image/png;base64," + Base64.encodeBase64String(successBytes);
          String successSrc = "data:image/png;base64," + Base64.encodeBase64String(successBytes);
          String failureSrc = "data:image/png;base64," + Base64.encodeBase64String(failureBytes);

          String enrollmentStatus = (String)_window.eval("enroll('" + fmdHex + "','" + src + "','" + successSrc + "','" + failureSrc + "')");
        } catch (Exception e) {}
      }
    }

    scanner.close();
  }

  private void initUI() {
    this.setBounds(new Rectangle(0, 0, width, height));
    this.setPreferredSize(new Dimension(width, height));
    this.setLayout(null);
    this.setSize(width, height);

    _panel = new JPanel();
    _panel.setLayout(null);
    _panel.setSize(width, height);
    this.add(_panel);
  }

  @Override
  public void actionPerformed(ActionEvent event) {
    // if (event.getSource().equals(scanBtn)) {
    //   scanBtnEvent();
    // }
  }

  public class EnrollmentCallback implements Engine.EnrollmentCallback {
    private FingerprintScanner _scanner;
    private Engine _engine;
    private CaptureResult _result;
    private ImageRenderer _renderer;
    private boolean _startedEnrollment;

    public EnrollmentCallback(FingerprintScanner scanner, Engine engine, ImageRenderer renderer, boolean startedEnrollment) {
      this._scanner = scanner;
      this._engine = engine;
      this._renderer = renderer;
      this._startedEnrollment = startedEnrollment;
    }

    public Engine.PreEnrollmentFmd GetFmd(Fmd.Format format) {
      Engine.PreEnrollmentFmd preFmd = null;

      while (null == preFmd) {
        try {
          if (_startedEnrollment) {
            _window.call("setStatus", new Object[] { "Place finger on reader again. It is necessary to capture multiple captures of your finger for better quality." });
          }
          _scanner.capture();
          _result = ((DigitalPersonaScanner)_scanner).getCaptureResult();
          _startedEnrollment = true;

          Fmd fmd = _engine.CreateFmd(_result.getImage(), Fmd.Format.ANSI_378_2004);

          String fmdHex = Hex.encodeHexString(fmd.getData());
          String imageBase64 = Base64.encodeBase64String(_result.getImage().getViews()[0].getImageData());

          BufferedImage tmp = _renderer.getImageFromFid(_result.getImage());

          ByteArrayOutputStream bytesOut = new ByteArrayOutputStream();
          ImageIO.write(tmp, "PNG", bytesOut);
          byte[] bytes = bytesOut.toByteArray();

          String src = "data:image/png;base64," + Base64.encodeBase64String(bytes);

          _window.call("setImageSrc", new Object[] { src });
          _window.call("setStatus", new Object[] { "Finger was scanned." });
          Thread.sleep(1000);

          if (_result.getQuality() == Reader.CaptureQuality.GOOD) {
            preFmd = new Engine.PreEnrollmentFmd();
            preFmd.fmd = fmd;
            preFmd.view_index = 0;
          }
        } catch (Exception e) {
          e.printStackTrace();
        }
      }

      return preFmd;
    }

    public CaptureResult getCaptureResult() {
      return _result;
    }
  }

}