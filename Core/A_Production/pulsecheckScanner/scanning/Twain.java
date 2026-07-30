package scanning;

import io.Logger;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;

import javax.imageio.ImageIO;
import javax.imageio.stream.ImageOutputStream;
import javax.imageio.stream.MemoryCacheImageOutputStream;

import presentation.DefaultView;

import com.asprise.util.jtwain.JTwainException;
import com.asprise.util.jtwain.Source;
import com.asprise.util.jtwain.SourceManager;

import exceptions.PulsecheckException;

public class Twain implements Scanner {
	private Logger logger;
	private String[] sourceList;    // List of source names available
	private Source selectedSource;  // Selected Source for scanning
	private String selectedSourceName;
	private int pageNumber = 0;
	
	private DefaultView parent;
	
	private static String LIBRARY_PATH;  // Path to dll
	
	public Twain(DefaultView parent) throws PulsecheckException{
		this.logger = Logger.instance();
		this.parent = parent;
		init();
	}
	
	private String loadDLLFromJar() throws PulsecheckException {
		InputStream inputStream = this.getClass().getResourceAsStream("/resources/dlls/AspriseJTwain.dll");
		if (inputStream == null) {
			throw new PulsecheckException(PulsecheckException.DLL_NOT_FOUND);
		}
		
		byte[] buffer = new byte[1024];
		int read = -1;
		try {
			deleteExistingDLLs();
			
			File dllTempFile = File.createTempFile("AspriseJTwain", ".dll");
			
			FileOutputStream fileStream = new FileOutputStream(dllTempFile);
			
			while ((read = inputStream.read(buffer)) != -1) {
				fileStream.write(buffer, 0, read);
			}
			
			fileStream.close();
			inputStream.close();
			
			return dllTempFile.getAbsolutePath();
			
		} catch (IOException e) {
			throw new PulsecheckException(PulsecheckException.DLL_NOT_FOUND);
		}
	}
	
	
	private void deleteExistingDLLs() {
		File tempDir = new File(System.getProperty("java.io.tmpdir"));
		File[] files = tempDir.listFiles();
		
		if (files.length < 1) {
			return;
		}
		
		for (File file : files) {
			if (file.getName().startsWith("AspriseJTwain")) {
				if (!file.delete()) {
					logger.print("Could not delete " + file.getName());
					logger.debug("Could not delete " + file.getName());
				}
			}
		}
	}
	
	
	private void setupSourceManager() throws PulsecheckException {
		// Set up the dll library for TWAIN
		LIBRARY_PATH = loadDLLFromJar();
		logger.print(LIBRARY_PATH);
		SourceManager.setLibraryPath(LIBRARY_PATH);
	}
	
	
	private void init() throws PulsecheckException {
		try {
			setupSourceManager();
			Source[] sources = SourceManager.instance().getAllSources();
			
			if (sources == null ||sources.length < 1) {
				throw new PulsecheckException("No TWAIN scanners/devices installed.", PulsecheckException.NO_DEVICES_INSTALLED);
			}
			
			/*
			 * Running getAllSources before selecting a source results in corrupted source connections
			 *  being created by the native call in the SourceManager source
			 * To prevent this from happening, we need to shutdown the SourceManager and reopen it
			 * 
			 */
			SourceManager.closeSourceManager();
			sourceList = new String[sources.length];
			
			int length = sources.length;
			for (int i=0; i<length; i++) {
				sourceList[i] = sources[i].getSourceName();
			}
			
		} catch (PulsecheckException e) {
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			throw e;
		} catch (JTwainException e) {
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			throw new PulsecheckException(PulsecheckException.SOURCE_MANAGER_ERROR);
		}
	}
	
	
	@Override
	public String[] getScannerList() {
		return sourceList;
	}
	
	
	@Override
	public boolean selectScannerByName(String name) throws PulsecheckException {
		for (String s : sourceList) {
			if (s.equalsIgnoreCase(name)) {
				selectedSourceName = name;
				return true;
			}
		}
		throw new PulsecheckException(PulsecheckException.DRIVER_NOT_FOUND);
	}
	
	
	@Override
	public boolean needMode() {
		return false;
	}
	
	
	@Override
	public String[] getModes() throws PulsecheckException {
		return null;
	}
	
	
	@Override
	public boolean selectMode(String modeName) {
		return false;
	}
	
	
	@Override
	public byte[] scan() throws PulsecheckException {
		byte[] documentBytes = null;
		try {
			BufferedImage document;
			ImageIO.setUseCache(false); // do NOT write to disk
			
			ByteArrayOutputStream outputStream = new ByteArrayOutputStream();
			ImageOutputStream imageStream = new MemoryCacheImageOutputStream(outputStream);
			logger.print("Attempting to get image");
			logger.debug("Attempting to get image");
			selectedSource.setPixelType(2); // TWPT_RGB
			selectedSource.setBitDepth(24); // 24-bit color
			document = selectedSource.acquireImageAsBufferedImage();
			logger.print("Got image");
			logger.debug("Got image");
			ImageIO.write(document, "jpg", imageStream);
			logger.print("Converted image stream");
			logger.debug("Converted image stream");
			documentBytes = outputStream.toByteArray();
			logger.print("Got document bytes from stream");
			logger.debug("Got document bytes from stream");
			
			imageStream.close();
			outputStream.close();
			
			logger.print("Closed all streams");
			logger.debug("Closed all streams");
			
			return documentBytes;
		}
		catch (JTwainException e) {
			// Error in capturing image
			// If multipage scanning, and we've got at least one page already, this isn't an error
			img_count = parent.getImagesAcquired();
			logger.debug("scanned pages is " + img_count);
			if (img_count > 0) {
				logger.print("Reached end of multipage scan.");
				logger.debug("Reached end of multipage scan.");
				return new byte[0];
			} else {
				logger.print("Failed to acquire an image, printing message and stacktrace.");
				logger.debug("Failed to acquire an image, printing message and stacktrace.");
				logger.logStackTrace(e.getStackTrace(), e.getMessage());
				throw new PulsecheckException(PulsecheckException.ACQUIRE_IMAGE_ERROR);
			}
		}
		catch (IOException e) {
			// Error in converting to bytestream
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			throw new PulsecheckException(PulsecheckException.BYTESTREAM_ERROR);
		}
	}
	
	
	// We need to do the actual select source within our spawned thread because TWAIN is NOT thread safe
	private boolean selectSourceForInstance() throws PulsecheckException{
		try {
			selectedSource = SourceManager.instance().selectSourceByName(selectedSourceName);
			if (selectedSource == null) {
				logger.print("Can't connect to " + selectedSourceName);
				logger.debug("Can't connect to " + selectedSourceName);
				throw new PulsecheckException(PulsecheckException.DEVICE_NOT_FOUND);
			}
		} catch (JTwainException e) {
			logger.print("Twain exception with source manager");
			logger.debug("Twain exception with source manager");
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			throw new PulsecheckException(PulsecheckException.DEVICE_NOT_FOUND);
		}
		return true;
	}
	
	
	private double parseDPI() {
		try {
			return Double.parseDouble(parent.getParameter("dpi"));
		} catch (NumberFormatException e) {
			logger.debug("Could not parse dpi - " + parent.getParameter("dpi"));
			logger.print("Could not parse dpi - " + parent.getParameter("dpi"));
		}
		return 75; // default the dpi value
	}
	
	private void openSource() throws JTwainException, PulsecheckException {
		// Spawning a thread - JTwain is NOT thread safe so lets open a connection in this thread only [run method]
		SourceManager.instance();
		selectSourceForInstance();
		selectedSource.open();
		if (!selectedSource.getDeviceOnline()) {
			throw new PulsecheckException(PulsecheckException.DEVICE_NOT_FOUND);
		}
	}
	
	
	@Override
	public void run() {
		double dpi = parseDPI();
		parent.getScanButton().setEnabled(false);
		
		try {
			if (selectedSourceName == null) {
				throw new PulsecheckException(PulsecheckException.DEVICE_NOT_FOUND);
			}
			openSource();
			selectedSource.setXResolution(dpi);
			selectedSource.setYResolution(dpi);
			
			if (!selectedSource.getUIControllable()) {
				logger.debug("This device can't be controlled without UI - " + selectedSource.getSourceName());
			}
			selectedSource.setUIEnabled(false);
			
			do {
				pageNumber++;
				byte[] document = scan();
				parent.upload(document, pageNumber);
			} while (selectedSource.hasMoreImages());
		} catch (JTwainException e) {
			logger.print("Scanning Exception");
			logger.debug("Scanning Exception");
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			e.printStackTrace();
			parent.setErrorState(true);
		} catch (PulsecheckException e) {
			handlePulsecheckExceptionOnScan(e);
		} finally {
			SourceManager.closeSourceManager();
			logger.print("closed source");
			logger.debug("closed source and got " + pageNumber + " pages.");
			parent.doneScanning();
		}
	}
	
	
	private void handlePulsecheckExceptionOnScan(PulsecheckException e) {
		int action = -1;
		logger.logErrorCode(e.getErrorCode());
		parent.setErrorState(true);
		switch (e.getErrorCode()) {
			case PulsecheckException.DEVICE_NOT_FOUND:
				dialogs.ScanningDialog.deviceNotFound(parent, selectedSource.getSourceName());
				logger.print("Can't reach " + selectedSource.getSourceName());
				logger.debug("Can't reach " + selectedSource.getSourceName());
				break;
			case PulsecheckException.BYTESTREAM_ERROR:
				logger.print("Image Bytestream error");
				logger.debug("Image Bytestream error");
				action = dialogs.ScanningDialog.byteConversionError(parent, pageNumber);
				parent.scanningError(action);
				break;
			case PulsecheckException.ACQUIRE_IMAGE_ERROR:
				logger.print("Image acquire error");
				logger.debug("Image acquire error");
				//action = dialogs.ScanningDialog.acquireImageError(parent, pageNumber);
				//parent.scanningError(action);
				parent.scanningError(1);
				break;
			default:
				action = dialogs.ScanningDialog.twainScanningError(parent, pageNumber);
				parent.scanningError(action);
				break;
		}
		logger.close();
		parent.refreshPage();
		System.exit(0);
	}
	
}