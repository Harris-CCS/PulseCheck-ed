package dialogs;

import presentation.DefaultView;

public class ScanningDialog extends ErrorDialog{
	
	public static int paperJamError(DefaultView parent, int pageCount) {
		String message = "The scan could not be completed due to a paper jam.\n"
			+ "Click OK to keep the pages already scanned or click DELETE to delete the "
			+ "pages already scanned. \n" + pageCount + " pages scanned.";
		Object[] buttons = {"OK", "DELETE"};
		return showConfirmation(message, title, buttons, parent);
	}
	
	public static int paperFeederProblem(DefaultView parent, int pageCount) {
		String message = "The scan could not be completed due to a problem with the document feeder.\n"
			+ "Click OK to keep the pages already scanned or click DELETE to delete the pages already scanned.\n";
		Object[] buttons = {"OK", "DELETE"};
		return showConfirmation(message, title, buttons, parent);
	}
	
	public static void paperFeederEmpty(DefaultView parent) {
		showMessage("The scan could not be started because the paper is not detected. "
			+ "Check that the paper is loaded correctly.", title, parent);
	}
	
	public static int twainScanningError(DefaultView parent, int pageCount) {
		if (pageCount > 1) {
			String message = "The scan could not be completed due to a problem with the scanner.\n"
				+ "Click OK to keep the pages already scanned or click DELETE to delete the "
				+ "pages already scanned.\n" + pageCount + " pages scanned.";
			Object[] buttons = {"OK", "DELETE"};
			return showConfirmation(message, title, buttons, parent);
		} else {
			String message = "The scan could not be completed due to a problem with the scanner.\n";
			showMessage(message, title, parent);
			return -1;
		}
	}
	
	public static int acquireImageError(DefaultView parent, int pageCount) {
		if (pageCount > 1) {
			String message = "The scan could not be completed due to a problem acquiring an image.\n"
					+ "Click OK to keep the pages already scanned or click DELETE to delete the "
					+ "pages already scanned.\n" + (pageCount -1) + " pages scanned.";
			Object[] buttons = {"OK", "DELETE"};
			return showConfirmation(message, title, buttons, parent);
		} else {
			String message = "The scan could not be completed due to a problem acquiring an image.\n";
			showMessage(message, title, parent);
			return -1;
		}
	}
	
	
	public static void deviceNotFound(DefaultView parent, String deviceName) {
		String message = "The scan could not start because the device [" + deviceName + "] \nis not available.\n"
			+ "Check that the device is installed and turned on.";
		showMessage(message, title, parent);
	}
	
	
	public static void dllNotFound(DefaultView parent, int errorCode) {
		String message =  "Error [" + errorCode + "] " + " Could not load scanning software";
		showMessage(message, title, parent);
	}
	
	
	public static void noDevicesInstalled(DefaultView parent) {
		String message =  "No compatible scanners installed.";
		showMessage(message, title, parent);
	}
	
	
	public static int byteConversionError(DefaultView parent, int pageCount) {
		String message = "The scan could not be completed to due an internal error.\n"
			+ "Click OK to keep the pages already scanned or click DELETE to delete"
			+ "the pages already scanned.]n" + pageCount + " pages scanned.";
		Object[] buttons = {"OK", "DELETE"};
		return showConfirmation(message, title, buttons, parent);
	}
	
}
