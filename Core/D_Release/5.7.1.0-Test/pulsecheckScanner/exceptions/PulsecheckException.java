package exceptions;

public class PulsecheckException extends Exception {
	private static final long serialVersionUID = 4579814128233772222L;
	
	// General errors
	public static final int GENERAL_ERROR        = 1;  // Unknown error thrown, ideally we should never throw this
	public static final int NO_DEVICES_INSTALLED = 2;  // Source Managers found no compatible devices
	public static final int DEVICE_NOT_FOUND     = 3;  // Attempt to select a device that is not in the list of devices, is uninstalled, or unavailable at the moment
	public static final int MISSING_PARAMETERS   = 4;  // Missing applet parameters
	public static final int SCANNING_ERROR       = 5;  // Null page and also means document was not fully captured in scanner so it returned nothing
	public static final int BYTESTREAM_ERROR     = 6;  // Error writing bytestream to byte[]
	public static final int UPLOAD_ERROR         = 7;  // Error in uploading the page, returned non 200 http response
	public static final int JSON_PARSE_ERROR     = 8;  // Error in parsing the JSON to create a new JSON object (json.parser returned NULL)
	
	// TWAIN specific errors
	public static final int DRIVER_NOT_FOUND     = 100;  // Attempt to load TWAIN driver for device where driver DNE
	public static final int DLL_NOT_FOUND        = 101;  // Error in finding/loading TWAIN DLL
	public static final int SOURCE_MANAGER_ERROR = 102;  // SourceManager.instance() error
	public static final int ACQUIRE_IMAGE_ERROR  = 103;  // Twain driver had an error obtaining an image from the scanner (thrown by acquireImageAsBufferedImage)
	
	// WIA specific errors
	public static final int NO_FUNCTIONAL_UNITS  = 200;  // Unable to query functional units for device
	public static final int DEVICE_QUERY_ERROR   = 201;  // Error in getting the list of devices from the manager
	public static final int FEEDER_PAPER_EMPTY   = 202;  // The document feeder is empty, if 1 page successful then this is a false positive as we are done scanning
	public static final int FEEDER_PAPER_JAM     = 203;  // Document feeder has a paper jam
	public static final int FEEDER_PAPER_PROBLEM = 204;  // Problem with the document feeder
	public static final int FEEDER_DONE          = 205;  // Done scanning using the document feeder, this exception is conditional on 202
	public static final int SCAN_CANCELLED       = 206;  // User cancelled scan, we need to interrupt the scanning thread
	public static final int DEVICE_TIMEOUT       = 207;  // Timeout limit reached when trying to scan a document from the device
	
	protected int errorCode = 0;
	
	public PulsecheckException() {
		super();
	}
	
	public PulsecheckException(int errorCode) {
		super();
		this.errorCode = errorCode;
	}
	
	public PulsecheckException(String message) {
		super(message);
	}
	
	public PulsecheckException(String message, int errorCode) {
		super(message);
		this.errorCode = errorCode;
	}
	
	public PulsecheckException(String message, Throwable cause, int errorCode) {
		super(message, cause);
	}
	
	public PulsecheckException(Throwable cause, int errorCode) {
		super(cause);
	}
	
	public void setErrorCode(int errorCode) {
		this.errorCode = errorCode;
	}
	
	public int getErrorCode() {
		return errorCode;
	}
}
