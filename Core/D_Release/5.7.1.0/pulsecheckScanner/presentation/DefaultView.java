package presentation;

import io.JSON;
import io.Logger;
import io.UserPreferences;

import java.awt.Color;
import java.awt.Container;
import java.awt.Dimension;
import java.awt.Font;
import java.awt.Rectangle;
import java.awt.event.ActionEvent;
import java.awt.event.ActionListener;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;

import javax.swing.JButton;
import javax.swing.JComboBox;
import javax.swing.JLabel;
import javax.swing.JPanel;
import javax.swing.JProgressBar;
import javax.swing.border.LineBorder;

import net.DispatcherService;
import net.Uploader;
import netscape.javascript.JSObject;

import org.json.simple.JSONArray;
import org.json.simple.parser.ParseException;

import scanning.Scanner;
import scanning.Twain;
import scanning.WIA;
import eventListeners.updateModeListener;
import exceptions.PulsecheckException;


/**
 * The Class DefaultView.
 * 
 * @author zsyed
 */
public class DefaultView extends Container implements ActionListener{
	/** The Constant serialVersionUID. */
	private static final long serialVersionUID = -2523995623710979377L;
	
	/** The main panel that holds all the GUI items and has the background */
	private JPanel panel;
	
	/** List of scanners or scanner drivers depending on TWAIN/WIA */
	private JComboBox scannerList;
	
	/** List of available scanner modes if WIA, hidden for TWAIN */
	private JComboBox scannerMode;
	
	/** The progress bar for WIA */
	private JProgressBar progressBar;
	
	/** The lbl scanner. */
	private JLabel lblScanner;
	
	/** The lbl mode. */
	private JLabel lblMode;
	
	/** The scan btn. */
	private JButton scanBtn;
	
	/** The lbl total pages scanned for WIA */
	private JLabel lblTotalPagesScanned;
	
	/**  The lbl for page count for WIA. */
	JLabel pageCount;
	
	/** The scanner driver, WIA or TWAIN driver class */
	private Scanner scannerDriver;
	
	/** The preferences. */
	private UserPreferences preferences;
	
	/** The logger. */
	private Logger logger;
	
	/**  The thread/task dispatcher service. */
	private DispatcherService dispatcher;
	
	/** The scan task. */
	private Thread scanTask;
	
	/** The parameters for the applet */
	private Map<String, String> parameters = new HashMap<String, String>();
	
	/** The browser window reference. */
	private JSObject window;
	
	/** The job count [Upload threads]. */
	private int jobCount = 0;
	
	/** currently scanning flag */
	private boolean currentlyScanning = false;
	
	/** The error state. */
	private boolean errorState = false;
	
	/** The job count lock. */
	private Object jobCountLock = new Object();
	
	/** The lock for adding finished uploads to the page tracker */
	private Object pageTrackerLock = new Object();
	
	/** Keep track of successful consecutive page uploads */
	private int successfulPages = 0;
	
	/** A list of the pages we've uploaded */
	private ArrayList<Integer> pageTracker = new ArrayList<>();
	
	/** Keep a count of scanned images */
	private int imagesAcquired = 0;
	
	/**
	 * Instantiates a new default view.
	 */
	public DefaultView() {
		this.setBounds(new Rectangle(0, 0, 450, 135));
		this.setPreferredSize(new Dimension(450, 135));
		this.setLayout(null);
		
		panel = new JPanel();
		panel.setBorder(new LineBorder(Color.LIGHT_GRAY));
		panel.setBounds(0, 0, 450, 135);
		panel.setBackground(Color.decode("#ededed"));
		add(panel);
		panel.setLayout(null);
		
		progressBar = new JProgressBar();
		progressBar.setBounds(10, 11, 430, 14);
		progressBar.setVisible(false);
		progressBar.setStringPainted(true);
		panel.add(progressBar);
		
		lblScanner = new JLabel("Scanner:");
		lblScanner.setBounds(10, 32, 58, 23);
		lblScanner.setFont(new Font("Arial", Font.PLAIN, 12));
		panel.add(lblScanner);
		
		lblMode = new JLabel("Mode:");
		lblMode.setBounds(10, 62, 48, 23);
		lblMode.setFont(new Font("Arial", Font.PLAIN, 12));
		panel.add(lblMode);
		
		scannerList = new JComboBox();
		scannerList.setBounds(67, 33, 373, 20);
		scannerList.setFont(new Font("Arial", Font.PLAIN, 14));
		panel.add(scannerList);
		
		scannerMode = new JComboBox();
		scannerMode.setBounds(67, 65, 373, 20);
		scannerMode.setFont(new Font("Arial", Font.PLAIN, 14));
		panel.add(scannerMode);
		
		this.setSize(450, 135);
	}
	
	/**
	 * Position scan button.
	 *
	 * @param verticalAdjust the vertical adjust
	 */
	public void positionScanButton(int verticalAdjust) {
		scanBtn = new JButton("Scan");
		scanBtn.addActionListener(this);
		scanBtn.setBounds(336, 95 + verticalAdjust, 104 , 23);
		panel.add(scanBtn);
		
		panel.validate();
		panel.repaint();
		
		this.validate();
		this.repaint();
	}
	
	
	/**
	 * Position pages scanned section.
	 *
	 * @param verticalAdjust the vertical adjust
	 */
	public void positionPagesScannedSection (int verticalAdjust) {
		lblTotalPagesScanned = new JLabel("Total Pages Scanned: ");
		lblTotalPagesScanned.setVisible(false);
		lblTotalPagesScanned.setFont(new Font("Arial", Font.BOLD, 12));
		lblTotalPagesScanned.setBounds(10, 95 + verticalAdjust, 126, 20);
		panel.add(lblTotalPagesScanned);
		
		pageCount = new JLabel("0");
		pageCount.setVisible(false);
		pageCount.setFont(new Font("Arial", Font.BOLD, 12));
		pageCount.setBounds(146, 95 + verticalAdjust, 75 , 20);
		panel.add(pageCount);
		
		panel.validate();
		panel.repaint();
		
		this.validate();
		this.repaint();
	}
	
	
	/**
	 * Inits the applet view and any dependencies
	 *
	 * @throws PulsecheckException the pulsecheck exception
	 */
	public void init() throws PulsecheckException{
		logger.debug("Applet View Init");
		dispatcher = new DispatcherService(); // Default max 5 concurrent upload streams
		preferences = new UserPreferences("pulsecheckScanningPreferences.ini");
		
		// If we switched driver type, then the user preference file is invalid
		boolean switchedDrivers = preferences.get("driver_type") != this.parameters.get("driverType");
		preferences.set("driver_type", parameters.get("driverType"));
		logger.print("driver type is " + parameters.get("driverType"));
		logger.debug("driver type is " + parameters.get("driverType"));
		try {
			//scannerDriver = this.parameters.get("driverType").equalsIgnoreCase("T") ? new Twain(this) : new WIA(this);
			if (this.parameters.get("driverType").equalsIgnoreCase("T")) {
				logger.print("Using Twain driver");
				logger.debug("Using Twain driver");
				scannerDriver = new Twain(this);
			} else {
				logger.print("Using WIA driver");
				logger.debug("Using WIA driver");
				scannerDriver = new WIA(this);
			}
		
			// We throw an exception already if scannerList is empty (no need to double check here)
			String[] scanners = scannerDriver.getScannerList();
			
			for (String scanner : scanners) {
				scannerList.addItem(scanner);
			}
			
			// Get the sticky settings from the user preference file (if exists)
			String defaultDevice = preferences.get("default_device");
			String defaultMode   = preferences.get("default_mode");
			
			// Set the default device as a sticky setting
			if (defaultDevice != null) {
				// Selecting scanner here for WIA so we can query available modes
				// No need for twain (as this would fire a selectSource window
				if (parameters.get("driverType").equalsIgnoreCase("W") && !switchedDrivers) {
					scannerDriver.selectScannerByName(defaultDevice);
				}
				scannerList.setSelectedItem(defaultDevice);
			}
			
			// Hide the mode for Twain and show it for WIA
			getLabelMode().setVisible(scannerDriver.needMode());
			getScannerMode().setVisible(scannerDriver.needMode());
			
			if (scannerDriver.needMode()) {
				// Add a new event listener for the scanner list to update the available scanner modes
				scannerList.addItemListener(new updateModeListener(scannerDriver, scannerMode));
				// Clear the dropdown to ensure we only show the currently selected scanner's mode list
				scannerMode.removeAllItems();
				
				// Get the modes for the currently selected scanner and put them in the dropdown
				String[] modes = scannerDriver.getModes();
				for (String mode : modes) {
					scannerMode.addItem(mode);
				}
				
				// Make the mode a sticky setting too
				if (defaultMode != null) {
					scannerMode.setSelectedItem(defaultMode);
				}
			}
			
			int verticalAdjust = scannerDriver.needMode() ? 0 : -30; // Leave the positioning as-is for mode visible else move everything up 20px
			positionScanButton(verticalAdjust);
			positionPagesScannedSection(verticalAdjust);
			
		}
		catch (PulsecheckException e) {
			logger.logErrorCode(e.getErrorCode());
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			if (e.getErrorCode() == PulsecheckException.DLL_NOT_FOUND) {
				logger.print("DLL not found.");
				logger.debug("DLL not found.");
			} else if (e.getErrorCode() == PulsecheckException.NO_DEVICES_INSTALLED) {
				dialogs.ScanningDialog.noDevicesInstalled(this);
			}
			throw e; // Throw e to Main Application so that it can destroy itself
		}
	}
	
	// Let the browser know the applet view was loaded successfully
	public void viewLoaded() {
		window.call("clearAppletLaunchTimeout", (Object) null);
	}
	
	/**
	 * Sets the window.
	 *
	 * @param window the new window
	 */
	public void setWindow(JSObject window) {
		this.window = window;
	}
	
	
	/**
	 * Gets the window.
	 *
	 * @return the window
	 */
	public JSObject getWindow() {
		return this.window;
	}
	
	/**
	 * Sets the scanner driver.
	 *
	 * @param scannerDriver the new scanner driver
	 */
	public void setScannerDriver(Scanner scannerDriver) {
		this.scannerDriver = scannerDriver;
	}
	
	
	/**
	 * Sets the parameter.
	 *
	 * @param key the key
	 * @param value the value
	 */
	public void setParameter(String key, String value) {
		parameters.put(key, value);
	}
	
	
	/**
	 * Gets the parameter.
	 *
	 * @param key the key
	 * @return the parameter
	 */
	public String getParameter(String key) {
		return parameters.get(key);
	}
	
	
	/**
	 * Sets the logger.
	 *
	 * @param logger the new logger
	 */
	public void setLogger(Logger logger) {
		this.logger = logger;
	}
	
	
	/**
	 * Sets the preferences.
	 *
	 * @param preferences the new preferences
	 */
	public void setPreferences(UserPreferences preferences) {
		this.preferences = preferences;
	}
	
	
	/* (non-Javadoc)
	 * @see java.awt.event.ActionListener#actionPerformed(java.awt.event.ActionEvent)
	 */
	@Override
	public void actionPerformed(ActionEvent event) {
		if (event.getSource().equals(scanBtn)) {
			scanBtnEvent();
		}
	}
	
	
	/**
	 * Scan button event.
	 * Start the scan process
	 */
	private void scanBtnEvent() {
		try {
			currentlyScanning = true;
			scannerDriver.selectScannerByName(scannerList.getSelectedItem().toString());
			preferences.set("default_device", scannerList.getSelectedItem().toString());
			if (scannerDriver.needMode()) {
				scannerDriver.selectMode(scannerMode.getSelectedItem().toString());
				preferences.set("default_mode", scannerMode.getSelectedItem().toString());
			}
			calculateLosecs();
			getDocumentName();
			scanTask = new Thread(scannerDriver);
			scanTask.start();
			window.call("toggleProgressIndicator", new Object[] {"1"});
			window.call("scanStarted", (Object) null);
			window.setMember("currentlyScanning", currentlyScanning);
		} catch (PulsecheckException e) {
			logger.logErrorCode(e.getErrorCode());
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			currentlyScanning = false;
		} catch (Exception e) {
			logger.print("Scanning Exception!");
			logger.debug("Scanning Exception!");
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			currentlyScanning = false;
		} finally {
			window.setMember("currentlyScanning", currentlyScanning);
		}
	}
	
	
	/**
	 * Calculate losecs.
	 */
	public void calculateLosecs() {
		// Only generate a new losecs if the losecs is 0 (new page)
		if (!this.getParameter("losecs").equals("0")) {
			return;
		}
		Object losecs = window.call("calculateLosecs", (Object) null);
		if (losecs != null) {
			logger.print("losecs: " + losecs);
			logger.debug("losecs: " + losecs);
		} else {
			logger.print("null losecs");
			logger.debug("null losecs");
		}
		parameters.put("losecs", losecs.toString());
	}
	
	
	/**
	 * Get the document name in the file description field 
	 * when hitting the scan button to get the "latest" value
	 */
	public void getDocumentName() {
		Object documentName = window.call("getDocumentName", (Object) null);
		if (documentName == null) {
			// Had an error, default to use the original document name and assume user didnt change it
			return;
		}
		parameters.put("documentName", documentName.toString());
	}
	
	/**
	 * Keep track of how many images we have acquired
	 */
	public void addImageAcquired() {
		imagesAcquired++;
		logger.debug("Acquired a new image, we have " + imagesAcquired + " now.");
	}
	
	/**
	 * Get a count of the images acquired
	 */
	public int getImagesAcquired() {
		return imagesAcquired;
	}
	
	// Spawn a new thread to do the uploading to prevent scanner from blocking
	/**
	 * Upload.
	 *
	 * @param page the page
	 * @param pageNumber the page number
	 */
	public void upload(byte[] page, int pageNumber) {
		if (page.length == 0) {
			logger.debug("0 byte page, not uploading.");
			return;
		}
		Uploader uploader = new Uploader(parameters.get("proto") + "//" + parameters.get("url") + "/ibex9w.ibx", pageNumber);
		
		uploader.setParent(this);
		uploader.addParam("p", parameters.get("ibex"));
		uploader.addParam("documentName", parameters.get("documentName"));
		uploader.addParam("page", pageNumber);
		uploader.addParam("losecs", parameters.get("losecs"));
		uploader.addParam("initialPageCount", parameters.get("initialPageCount"));
		uploader.addParam("deviceId", -88);  // Device id for "multipage scanners"
		uploader.addParam("method", "savePage");
		
		uploader.addCookie("seedG77a", parameters.get("authToken"), parameters.get("url"));
		
		uploader.addBinaryParam("remoteFile", page);
		
		logger.print("Uploading page number: " + pageNumber);
		logger.print("Uploading image length: " + page.length);
		
		logger.debug("Uploading page number: " + pageNumber);
		logger.debug("Uploading image length: " + page.length);
		
		dispatcher.addCommand(uploader);
	}
	
	
	/**
	 * Process upload result.
	 *
	 * @param responseString the response from http call in json format
	 * @param pageNumber the page number
	 */
	public void processUploadResult(String responseString, int pageNumber) {
		logger.print("Process Upload Result");
		logger.debug("Process Upload Result");
		logger.debug("Response String: " + responseString);
		
		JSON json = getAjaxJSON(responseString, "processUploadResult");
		/*
		 * Check if the upload was successful or not,
		 * On any errors ask the user to delete all scanned pages
		 * or keep the last successful consecutive page
		 */
		if (json == null) {
			return; // Could not parse, already logged this error in getAjaxJSON method
		}
		
		if (json.getBoolean("error")) {
			String errorMessage = "";
			JSONArray errorMessages = json.getArray("errorMessages");
			@SuppressWarnings("unchecked")
			Iterator<String> messages = errorMessages.iterator();
			while (messages.hasNext()) {
				errorMessage += messages.next() + "\n";
			}
			int action = dialogs.UploadingDialog.uploadErrorBackEnd(this, errorMessage);
			deletePagesOnError("uploading", action);
		}
		
		
		/*
		 * Add the page to the page tracker IF the upload was successful
		 */
		synchronized (pageTrackerLock) {
			pageTracker.add(Integer.valueOf(pageNumber));
			logger.print("Successful page " + pageNumber);
			logger.debug("Successful page " + pageNumber);
		}
	}
	
	
	public void deleteAllPages() {
		// Send a request to ibex9w to delete all pages
		Object result = window.call("deletePages", new Object[] { });
		JSON json = getAjaxJSON(result.toString(), "deleteAllPages");
		if (json.getBoolean("error")) {
			logDeleteFailure();
		}
	}
	
	
	public void deleteFirstErrorPageOnward() {
		// Sort the list for faster enumeration
		Collections.sort(pageTracker);
		// Keep track of the last successfully uploaded page sequence
		int lastSuccessfulPage = 0;
		int numberOfPages = pageTracker.size();
		boolean flag = true;
		// Loop in order and stop on any sequence breaks, high page in a sequence is the new trx entry
		do {
			if (!pageTracker.contains(lastSuccessfulPage + 1)) {
				flag = false;
			} else {
				lastSuccessfulPage++;
			}
		} while (flag && lastSuccessfulPage <= numberOfPages);
		// Result is a json object
		Object result = window.call("updatePageCountOnError", new Object[] { lastSuccessfulPage });
		JSON json = getAjaxJSON(result.toString(), "deleteFirstErrorPageOnward");
		if (json.getBoolean("error")) {
			logDeleteFailure();
		}
	}
	
	public void logDeleteFailure() {
		String msg = "Could not delete pages for " + parameters.get("ibex") + " and " + parameters.get("losecs");
		logger.print(msg);
		logger.debug(msg);
	}
	
	
	/**
	 * Upload error.
	 *
	 * @param pageNumber the page number
	 */
	public void uploadError(int pageNumber) {
		int action = dialogs.UploadingDialog.uploadError(this, pageNumber);
		deletePagesOnError("uploading", action);
		refreshAndDestroy();
	}
	
	/**
	 * Scanning error.
	 *
	 * @param action the action
	 */
	public void scanningError(int action) {
		deletePagesOnError("scanning", action);
	}
	
	/**
	 * There was either a scanning or uploading error
	 * User can either delete all pages scanned so far
	 * or opt to keep the first successful sequence
	 *
	 * @param errorType the error type
	 * @param action the action
	 */
	private void deletePagesOnError(String errorType, int action) {
		currentlyScanning = false;
		window.setMember("currentlyScanning", currentlyScanning);
		if (action == dialogs.ErrorDialog.DELETE) {
			logger.print("Error on " + errorType);
			logger.debug("Error on " + errorType);
			deleteAllPages();
		} else if (action == dialogs.ErrorDialog.OK) {
			// Keep the first sequence of successful uploads
			logger.debug("Deleting pages after first sequence break");
			deleteFirstErrorPageOnward();
		} else {
			// action == -1
			refreshAndDestroy();
		}
	}
	
	
	/**
	 * Increase job count.
	 */
	public void increaseJobCount() {
		// Uploads are concurrent, allow only 1 instance into critical zone
		synchronized (jobCountLock) {
			jobCount++;
			logger.print("+++++ Increasing job count to " + jobCount);
			logger.debug("+++++ Increasing job count to " + jobCount);
		}
	}
	
	
	/**
	 * Decrease job count.
	 */
	public void decreaseJobCount() {
		// Uploads are concurrent, allow only 1 instance into critical zone
		synchronized (jobCountLock) {
			jobCount--;
			logger.print("----- Decreasing Job Count to: " + jobCount);
			logger.debug("----- Decreasing Job Count to: " + jobCount);
			dispatcher.taskOrCommandFinished();
			
			/*
			 * If the dispatcher job count is 0, no more pending or running upload
			 * threads.
			 */
			if (!currentlyScanning && dispatcher.getJobCount() < 1) {
				//Refresh the page since we are done scanning AND uploading
				logger.print("Refreshing Page, scanning complete.");
				logger.debug("Refreshing Page, scanning complete.");
				// Successful completion of scan job, update trx
				updatePageCount();
				refreshAndDestroy();
			}
		}
	}
	
	
	/**
	 * Refresh and destroy.
	 */
	public void refreshAndDestroy() {
		if (this.errorState) {
			logger.print("error state is true");
			logger.debug("error state is true");
		}
		window.call("reloadPage", (Object) null);
		this.destroy(); // Ensure all threads are done
	}
	
	
	/**
	 * Scanning is complete, wait for the uploads to finish
	 * and then refresh the page.
	 */
	public void doneScanning() {
		logger.print("Done Scanning");
		logger.debug("Done Scanning");
		currentlyScanning = false;
		window.setMember("currentlyScanning", currentlyScanning);
		if (errorState) {
			refreshAndDestroy();
		}
	}
	
	
	/**
	 * Send a POST request to ibex9w to set the trx page count to the correct value
	 */
	public void updatePageCount() {
		successfulPages = pageTracker.size(); // We had no errors so we can reliably get the page count
		logger.print("Updating page count to " + successfulPages);
		logger.debug("Updating page count to " + successfulPages);
		int max_retry = 3;
		int count = 0;
		boolean trxStatus = false;
		
		do {
			// Try to set the trx entry for this job and retry up to 3 times
			Object result = window.call("updatePageCount", new Object[]{ parameters.get("documentName"), successfulPages });
			JSON json = getAjaxJSON(result.toString(), "updatePageCount");
			trxStatus = json.getBoolean("trxStatus");
			count++;
		} while (count < max_retry && !trxStatus);
		// Could not set the trx entry successfully
		if (!trxStatus) {
			logTrxFailure();
		}
	}
	
	
	public void logTrxFailure() {
		String msg = "[FAILED] could not set the page count for ibex "
			+ parameters.get("ibex") + " and losecs " + parameters.get("losecs")
			+ " and document name " + parameters.get("documentName");
		logger.print(msg);
		logger.debug(msg);
	}
	
	
	public JSON getAjaxJSON(String jsonString, String errorType) {
		try {
			logger.debug("Got the following JSON string: " + jsonString);
			JSON json = new JSON(jsonString);
			return json;
		} catch (ParseException e) {
			logger.print("Could not parse on " + errorType);
			logger.debug("Could not parse on " + errorType);
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
		} catch (PulsecheckException e) {
			logger.debug("Tried to parse: " + jsonString);
			logger.logErrorCode(e.getErrorCode());
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
		}
		return null;
	}
	
	/**
	 * Sets the error state.
	 *
	 * @param errorState the new error state
	 */
	public void setErrorState( boolean errorState ) {
		this.errorState = errorState;
	}
	
	
	/**
	 * Refresh the browser page [also automatically destroys applet].
	 */
	public void refreshPage() {
		window.call("reloadPage", (Object) null);
	}
	
	/**
	 * Gets the error state.
	 *
	 * @return the error state
	 */
	public boolean getErrorState() {
		return errorState;
	}
	
	/**
	 * Destroy the view dependencies
	 */
	public void destroy() {
		if (preferences != null) {
			preferences.save();
			preferences.close();
		}
		if (scanTask != null && scanTask.isAlive()) {
			scanTask.interrupt();
		}
		dispatcher.shutdown();
	}
	
	
	/**
	 * Gets the scanner list.
	 *
	 * @return the scanner list
	 */
	public JComboBox getScannerList() {
		return scannerList;
	}
	
	/**
	 * Gets the scanner mode.
	 *
	 * @return the scanner mode
	 */
	public JComboBox getScannerMode() {
		return scannerMode;
	}
	
	/**
	 * Gets the progress bar.
	 *
	 * @return the progress bar
	 */
	public JProgressBar getProgressBar() {
		return progressBar;
	}
	
	/**
	 * Gets the label scanner.
	 *
	 * @return the label scanner
	 */
	public JLabel getLabelScanner() {
		return lblScanner;
	}
	
	/**
	 * Gets the label mode.
	 *
	 * @return the label mode
	 */
	public JLabel getLabelMode() {
		return lblMode;
	}
	
	/**
	 * Gets the scan button.
	 *
	 * @return the scan button
	 */
	public JButton getScanButton() {
		return scanBtn;
	}
	
	
	/**
	 * Gets the label total pages scanned.
	 *
	 * @return the label total pages scanned
	 */
	public JLabel getLabelTotalPagesScanned() {
		return lblTotalPagesScanned;
	}
	
	/**
	 * Gets the label total pages scanned.
	 *
	 * @return the label total pages scanned
	 */
	public JLabel getPageCountLabel() {
		return pageCount;
	}
}
