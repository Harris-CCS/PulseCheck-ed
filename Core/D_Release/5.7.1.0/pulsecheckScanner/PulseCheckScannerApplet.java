import io.Logger;

import java.awt.Color;

import javax.swing.JApplet;

import netscape.javascript.JSObject;
import presentation.DefaultView;
import exceptions.PulsecheckException;

public class PulseCheckScannerApplet extends JApplet {
	/** Class serial id */
	private static final long serialVersionUID = 5646562319776652944L;
	
	private Logger logger;
	
	/*
	 * ---------- Applet Parameters ----------
	 * 
	 * ibex          - ibex number of patient
	 * documentName  - document name to store in trx table
	 * url           - base url of site to POST to
	 * authToken     - log in cookie to tie authenticated user session to scanning session
	 * debugMode     - turn on debugging -> default false
	 * driverType    - Which implementation to use (TWAIN, WIA, etc);
	 * 
	 */
	
	public PulseCheckScannerApplet() {
		DefaultView view = new DefaultView();
		setContentPane(view);
		this.getContentPane().setBackground(Color.LIGHT_GRAY);
	}
	
	
	private DefaultView getView() {
		return (DefaultView) getContentPane();
	}
	
	
	private void _init() {
		getView().setLogger(logger);
		try {
			getView().init();
			getView().setWindow(JSObject.getWindow(this));
			getView().viewLoaded();
		} catch (PulsecheckException e) {
			// Stack was printed to log file already
			if (e.getErrorCode() == PulsecheckException.DLL_NOT_FOUND) {
				dialogs.ScanningDialog.dllNotFound(getView(), e.getErrorCode());
			}
			this.destroy();
		} catch (netscape.javascript.JSException e) {
			// Could not get a reference to the browser window
		}
	}
	
	
	@Override
	public void start () {
		logger = Logger.instance(Boolean.valueOf(this.getParameter("debug"))); // true if string literal = true, false otherwise
		logger.debug("Getting parameters");
		String[] requiredParameters = {"ibex", "documentName", "url", "authToken", "driverType", "losecs", "initialPageCount", "dpi", "proto"};
		try {
			for (String requiredParameter : requiredParameters) {
				if (this.getParameter(requiredParameter) != null) {
					getView().setParameter(requiredParameter, this.getParameter(requiredParameter));
				} else {
					throw new PulsecheckException(PulsecheckException.MISSING_PARAMETERS);
				}
			}
		}
		catch (PulsecheckException e) {
			// One of the parameters is null, we need all the parameters to process this scan request
			logger.log("Missing parameters!");
			this.destroy();
		}
		_init();
	}
	
	
	@Override
	public void stop () {
		super.stop();
	}
	
	
	@Override
	public void destroy () {
		getView().destroy();
		if (logger != null) {
			logger.close();
		}
		super.destroy();
	}
	
}
