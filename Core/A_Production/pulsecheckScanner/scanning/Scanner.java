package scanning;

import exceptions.PulsecheckException;

/**
 * The Interface Scanner.
 * 
 * Purpose:  To provide an interface for implementation specific scanning methods (TWAIN and WIA)
 *
 * @author Zsyed
 *
 */
public interface Scanner extends Runnable {
	/**
	 * Gets the modes available for this device.
	 *
	 * @return the modes available for the current device
	 * @throws PulsecheckException the pulsecheck exception
	 */
	public String[] getModes() throws PulsecheckException;
	
	
	/**
	 * Get the list of scanner names.
	 *
	 * @return the scanner list
	 */
	public String[] getScannerList();
	
	
	/**
	 * Does this spec need to select the mode.
	 *
	 * @return true, if WIA; false, if TWAIN
	 */
	public boolean needMode();
	
	
	/**
	 * Run the scan on the device.
	 *
	 * @return byte array representing a single scanned page
	 * @throws PulsecheckException Scanning error(s)
	 */
	public byte[] scan() throws PulsecheckException;
	
	
	/**
	 * Select the mode (flatbed || ADF).
	 *
	 * @param modeName the mode name
	 * @return true, if successful
	 */
	public boolean selectMode(String modeName);
	
	
	/**
	 * Select scanner by name.
	 *
	 * @param name the name
	 * @return true, if successful
	 * @throws PulsecheckException the pulsecheck exception
	 */
	public boolean selectScannerByName(String name) throws PulsecheckException;
	
	
	/**
	 * Spawn a new thread to run the actual scan in to prevent the EDT from blocking
	 * Also allows for concurrent uploading as we get pages from the scanner
	 * 
	 */
	public void run();
	
}
