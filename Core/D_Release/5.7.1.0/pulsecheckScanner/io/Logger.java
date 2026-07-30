package io;

import java.text.SimpleDateFormat;
import java.util.Calendar;

/**
 * The Class Logger.
 */
public class Logger extends FileHandler {
	/** The debug mode. */
	protected boolean debugMode = false;
	
	private boolean didOutputToLog = false;
	
	/** The Constant LOG_FILE. */
	private static final String LOG_FILE = "pulsecheckScanner.log";
	
	private static Logger instance = null;
	
	/**
	 * Only call the parameterless version after we called
	 *  the other instance() methods with params to instantiate singleton
	 * 
	 */
	public static Logger instance() {
		if (instance == null) {
			// We should never reach here because we remembered to call instance() with params already!!
			return null;
		}
		return instance;
	}
	
	public static Logger instance(boolean debugMode) {
		if (instance == null) {
			instance = new Logger(debugMode);
		}
		return instance;
	}
	
	public static Logger instance(String rootDirectory, boolean debugMode) {
		if (instance == null) {
			instance = new Logger(rootDirectory, debugMode);
		}
		return instance;
	}
	
	/**
	 * Instantiates a new logger.
	 *
	 * @param debugMode the debug mode
	 */
	protected Logger(boolean debugMode) {
		super(LOG_FILE);
		this.debugMode = debugMode;
		init();
	}
	
	/**
	 * Instantiates a new logger.
	 *
	 * @param rootDirectory the root directory
	 * @param debugMode the debug mode
	 */
	protected Logger(String rootDirectory, boolean debugMode) {
		super(LOG_FILE, rootDirectory);
		this.debugMode = debugMode;
		init();
	}
	
	
	@Override
	public void close() {
		if (didOutputToLog){
			log("----------------------------------------------------------------" + newline);
		}
		super.close();
	}
	
	
	/**
	 * Prints the content to the log file if debugging is turned on
	 *
	 * @param content the content
	 */
	public void debug (String content) {
		if (debugMode) {
			StackTraceElement[] st = Thread.currentThread().getStackTrace();
			StackTraceElement t = st[2];
			String indents = new String(new char[st.length - 2]).replace("\0", "| "); // sets indentations
			String output = "[" + ts() + "] " + indents + t.getFileName() + ":" + t.getLineNumber() + " " + t.getMethodName() + "(): " + content;
			log(output);
		}
	}
	
	
	/**
	 * Init function
	 */
	private void init() {
		// In case rootDirectory is not home directory, then debugging info is lost,
		//   output to console to be able to find log file
		print("Opening log file at " + getFile());
		if (debugMode) {
			print("--- DEBUG MODE ---");
		}
		createFileIfNotExists(); 
		setupWriter(true); //append mode, not override mode
		logRuntimeInformation();
	}
	
	
	/**
	 * Log the content to the log file, or report to STDOUT
	 *
	 * @param content the content
	 */
	public void log (String content) {
		if (!didOutputToLog) {
			printLogHeader();
		}
		didOutputToLog = true;
		
		if (!write(content)) {
			print(getTimestamp() + " Could not write content: " + newline + content);
			return;
		}
	}
	
	
	/**
	 * Log runtime information.
	 */
	private void logRuntimeInformation() {
		String version = "Java version: " + Runtime.class.getPackage().getImplementationVersion();
		String bitMode = "Bit mode: " + System.getProperty("sun.arch.data.model") + " bit";
		debug(version);
		debug(bitMode);
		print(version);
		print(bitMode);
	}
	
	
	public void logStackTrace(StackTraceElement[] stack, String message) {
		int length = stack.length;
		StringBuilder trace = new StringBuilder();
		trace.append("START STACKTRACE").append(newline);
		for (int i = 0; i < length; i++) {
			trace.append(" ").append(stack[i].getClassName()).append(" ")
			     .append(stack[i].getMethodName()).append("() ")
			     .append("Line: ").append(stack[i].getLineNumber())
			     .append(newline);
		}
		trace.append("ENDED STACKTRACE").append(newline);
		log(message);
		if (trace.length() > 0) {
			log(trace.toString());
		}
	}
	
	/**
	 * Log the error code the to the log file for Pulsecheck Exceptions
	 * Also print the error code to the console
	 */
	public void logErrorCode(int errorCode) {
		// errorCode 0 is the default and means there is no error.
		if (errorCode == 0) {
			return;
		}
		log("Pulsecheck Error Code: " + errorCode);
		print("Pulsecheck Error Code: " + errorCode);
	}
	
	
	private void printLogHeader() {
		write("[" + ts() + "]" + newline + "----------------------------------------------------------------" + newline);
	}
	
	/**
	 * Get a timestamp
	 */
	private String ts() {
		return new SimpleDateFormat("yyyyMMdd HH:mm:ss.SSS").format(Calendar.getInstance().getTime());
	}
	
}
