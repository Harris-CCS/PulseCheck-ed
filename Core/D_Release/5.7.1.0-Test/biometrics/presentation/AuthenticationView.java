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
import imageprocessing.*;

import com.digitalpersona.uareu.*;

import netscape.javascript.JSObject;

public class AuthenticationView extends Container implements ActionListener {
  private final int width = 252;
  private final int height = 390;

  private ImageRenderer _renderer;

  private FingerprintScanners _scanners;
  private FingerprintScanner _scanner;
  private boolean _doScan = true;

  private JPanel _panel;
  private JSObject _window;

  public AuthenticationView(JSObject window) {
    this._window = window;
    this._renderer = new ImageRenderer();

    initUI();

    _scanners = new FingerprintScanners();
    _scanner = _scanners.getScanners().get(0);
    _scanner.open();

    com.digitalpersona.uareu.Engine engine = UareUGlobal.GetEngine();

    _doScan = true;
    while (_doScan = true) {
      boolean status = ((DigitalPersonaScanner)_scanner).getDeviceStatus();
      if (status) {
        _window.call("setStatus", new Object[] { "Ready to scan." });
        _window.call("setImageSrc", new Object[] { });
        try {
          _scanner.capture();
          CaptureResult result = ((DigitalPersonaScanner)_scanner).getCaptureResult();
          Fmd fmd = engine.CreateFmd(result.getImage(), Fmd.Format.ANSI_378_2004);
          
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

          String authStatus = (String)_window.eval("authenticate('" + fmdHex + "','" + src + "','" + successSrc + "','" + failureSrc + "')");
          if (authStatus.equals("ok")) {
            _doScan = false;
          }
        } catch (Exception e) {}
      }
    }

    _scanner.close();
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

}