import java.awt.*;
import java.awt.Color;
import javax.swing.JApplet;

import netscape.javascript.JSObject;

import presentation.AuthenticationView;
import presentation.EnrollmentView;

public class Biometrics extends JApplet {
  Container _view;
  JSObject _window;

  public Biometrics() {

  }

  @Override
  public void start() {
    _window = JSObject.getWindow(this);
    final String viewParam = getParameter("view");

    if (viewParam.equals("authentication")) {
      _view = new AuthenticationView(_window);
      setContentPane(_view);
    } else if (viewParam.equals("enrollment")) {
      _view = new EnrollmentView(_window);
      setContentPane(_view);
    }
  }

  @Override
  public void stop() {

  }

  @Override
  public void destroy() {

  }
}