package scanning;

import io.Logger;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.List;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

import javax.swing.SwingWorker;

import presentation.DefaultView;

import com.asprise.jia.Device;
import com.asprise.jia.FunctionalUnit;
import com.asprise.jia.JiaException;
import com.asprise.jia.JiaManager;
import com.asprise.jia.ScanProgressListener;

import exceptions.PulsecheckException;

public class WIA implements Scanner {
	private DefaultView parent; // Reference to the parent GUI.
	
	private Logger logger;
	
	private final String LICENSE_NAME = "JOHN_HUMANSKI";
	private final String LICENSE_CODE = "Ko21uLsspQLCWnPigkydHiP43O4CdBGjVhN0EUyvnN381rnMtQ0IqznIvnCyusHXh4";
	
	private List<Device> deviceList;
	private Device selectedDevice;
	private FunctionalUnit selectedMode;
	private boolean paperJamOrDone = false;
	private int pageNumber;
	
	private JiaManager manager;
	private ProgressWorker pw;
	
	
	public WIA (DefaultView parent) throws PulsecheckException {
		this.logger = Logger.instance();
		this.parent = parent;
		logger.print(parent.getLabelMode().getText());
		init();
	}
	
	
	private void init() throws PulsecheckException{
		System.setProperty("ASPRISE_JIA_LICENSE_NAME", LICENSE_NAME);
		System.setProperty("ASPRISE_JIA_LICENSE_CODE", LICENSE_CODE);
		this.pageNumber = 0;
		try {
			manager = JiaManager.getDefaultManager();
			deviceList = manager.getDevices();
			if (deviceList == null || deviceList.size() < 1) {
				throw new PulsecheckException(PulsecheckException.NO_DEVICES_INSTALLED);
			}
			selectedDevice = deviceList.get(0); // auto select first item, or have user preference override this default
		} catch (JiaException e) {
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			// Error in getting device list from manager
			throw new PulsecheckException(PulsecheckException.DEVICE_QUERY_ERROR);
		} catch (PulsecheckException e) {
			logger.logErrorCode(e.getErrorCode());
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			throw e;
		}
		catch (Exception e) {
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			e.printStackTrace();
		}
	}
	
	
	@Override
	public String[] getModes() throws PulsecheckException {
		List<FunctionalUnit> units = selectedDevice.getFunctionalUnits();
		if (units == null || units.size() < 1) {
			throw new PulsecheckException(PulsecheckException.NO_FUNCTIONAL_UNITS);
		}
		String[] modes = new String[units.size()];
		int length = modes.length;
		for (int i=0; i<length; i++) {
			modes[i] = units.get(i).getName();
		}
		return modes;
	}
	
	
	@Override
	public String[] getScannerList() {
		String[] deviceNames = new String[deviceList.size()];
		int length = deviceNames.length;
		for (int i=0; i<length; i++) {
			deviceNames[i] = deviceList.get(i).getName();
		}
		return deviceNames;
	}
	
	
	@Override
	public boolean needMode() {
		return true;
	}
	
	
	@Override
	public byte[] scan() throws PulsecheckException {
		pw = new ProgressWorker(logger, selectedMode);
		if (selectedMode.isDocumentFeeder()) {
			// Multipage Scanning
			logger.debug("Scanning mode [multipage]: " + selectedMode.getName());
			pw.setIsMultipage(true);
		} else {
			// Mode is probably flatbed but we want to default to single page scan for non-feeder modes
			logger.debug("Scanning mode [singlepage]: " + selectedMode.getName());
			pw.setIsMultipage(false);
		}
		pw.execute();
		try {
			pageNumber++;
			byte[] document = null;
			try {
				if (pageNumber == 1) { 
					// Page 1 means we are about to start connecting to the scanner
					//   Lets give the device a limit to connect to and 					
					document = (byte[]) pw.get(getTimeoutLimit(parseDPI()), TimeUnit.SECONDS);
				} else {
					document = (byte[]) pw.get();
				}
				
			} catch (TimeoutException e) {
				pw.cancel(true); // <--  mayInterruptIfRunning == true
				throw new PulsecheckException(PulsecheckException.DEVICE_TIMEOUT);
			}
			return document;
		} catch (InterruptedException e) {
			// Thread was shutdown, scan canceled, exit cleanly
			pw.cancel(true);
			throw new PulsecheckException(PulsecheckException.SCAN_CANCELLED);
		} catch (ExecutionException e) {
			
		}
		return null;
	}
	
	
	// Return the # of seconds to wait for first page depending on the dpi settings
	private int getTimeoutLimit(long dpi) {
		if (dpi <= 75) {
			return 15;
		}
		if (dpi <= 150) {
			return 30;
		}
		if (dpi <= 300) {
			return 45;
		} else {
			return 60;
		}
	}
	
	
	@Override
	public boolean selectMode(String modeName) {
		if (selectedDevice == null) {
			return false;
		}
		List<FunctionalUnit> units = selectedDevice.getFunctionalUnits();
		for (FunctionalUnit u : units) {
			if (u.getName().equalsIgnoreCase(modeName)) {
				selectedMode = u;
				return true;
			}
		}
		return false;
	}
	
	
	@Override
	public boolean selectScannerByName(String name) throws PulsecheckException {
		try {
			selectedDevice = manager.selectDeviceByIdOrName(name);
			if (selectedDevice == null) {
				throw new PulsecheckException(PulsecheckException.DEVICE_NOT_FOUND);
			}
			return true;
		} catch (JiaException e) {
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			throw new PulsecheckException(PulsecheckException.DEVICE_NOT_FOUND);
		}
	}
	
	
	private long parseDPI() {
		try {
			return Long.parseLong(parent.getParameter("dpi"));
		} catch (NumberFormatException e) {
			logger.debug("Could not parse dpi " + parent.getParameter("dpi"));
			logger.print("Could not parse dpi " + parent.getParameter("dpi"));
		}
		return 75;
	}
	
	
	@Override
	public void run() {
		paperJamOrDone = false;
		long dpi = parseDPI();
		parent.getLabelTotalPagesScanned().setVisible(true);
		parent.getPageCountLabel().setVisible(true);
		parent.getPageCountLabel().setText("0");
		try {
			selectedMode.setResolution(dpi);
			while (!paperJamOrDone) {
				parent.getProgressBar().setValue(0);
				parent.getProgressBar().setVisible(true);
				byte[] document = scan();
				if (document == null) {
					paperJamOrDone = true;
					break;
				}
				parent.getPageCountLabel().setText(String.valueOf(pageNumber));
				parent.upload(document, pageNumber);
			}
		}
		catch (PulsecheckException e) {
			logger.logErrorCode(e.getErrorCode());
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			if (e.getErrorCode() == PulsecheckException.DEVICE_TIMEOUT) {
				dialogs.ScanningDialog.deviceNotFound(parent, selectedDevice.getName());
			}
		} finally {
			parent.getProgressBar().setValue(0);
			parent.getProgressBar().setVisible(false);
			parent.doneScanning();
		}
	}
	
	
	public class ProgressWorker extends SwingWorker<Object, Object> {
		private FunctionalUnit scannerUnit;
		private Logger logger;
		boolean multipage = false;
		
		
		public ProgressWorker (Logger logger, FunctionalUnit scannerUnit){
			this.scannerUnit = scannerUnit;
			this.logger = Logger.instance();
		}
		
		public void setIsMultipage(boolean multipage) {
			this.multipage = multipage;
		}
		
		
		@Override
		protected byte[] doInBackground() throws Exception {
			byte[] document = null;
			paperJamOrDone = false;
			int action = -1;
			ByteArrayOutputStream outputStream;
			parent.getScanButton().setEnabled(false);
			try {
				outputStream = new ByteArrayOutputStream();
				scannerUnit.scan(outputStream, new ScanProgressListener() {
					@Override
					public void finished(String error) {
						logger.print("Finished scan in new thread");
					}
					
					@Override
					public void progress(int percent) {
						System.out.println(percent + "%");
						parent.getProgressBar().setValue(percent);
					}
					
					@Override
					public void started() {
						logger.print("Started scan in new thread");
					}
				});
				document = outputStream.toByteArray();
				outputStream.close();
				if (!multipage) {
					// Single page only so don't loop again.
					paperJamOrDone = true;
				}
			} catch (JiaException e) {
				paperJamOrDone = true;
				if (e.isFeederPaperEmpty() && pageNumber == 1) {
					// No page has been scanned yet, that means no paper was loaded to feeder
					logger.logErrorCode(PulsecheckException.FEEDER_PAPER_EMPTY);
					dialogs.ScanningDialog.paperFeederEmpty(parent);
					pageNumber = 0;
					parent.getScanButton().setEnabled(true);
				} else if (e.isFeederPaperEmpty()) {
					// PageNumber > 1 means pages have been scanned and we are done scanning (no more pages in feeder)
				} else if (e.isFeederPaperJam()) {
					logger.logErrorCode(PulsecheckException.FEEDER_PAPER_JAM);
					action = dialogs.ScanningDialog.paperJamError(parent, pageNumber);
				} else if (e.isFeederPaperProblem()) {
					logger.logErrorCode(PulsecheckException.FEEDER_PAPER_PROBLEM);
					action = dialogs.ScanningDialog.paperFeederProblem(parent, pageNumber);
				}
			} catch (IOException e) {
				// Error in converting from bytestream to byte[];
				paperJamOrDone = true;
				logger.logErrorCode(PulsecheckException.BYTESTREAM_ERROR);
				action = dialogs.ScanningDialog.byteConversionError(parent, pageNumber);
			} finally {
				if (action > -1) {
					parent.setErrorState(true);
					parent.scanningError(action);
					parent.doneScanning();
				}
			}
			return document;
		}
	}
}
