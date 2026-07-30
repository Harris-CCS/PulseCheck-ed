package io;

import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.File;
import java.io.FileNotFoundException;
import java.io.FileReader;
import java.io.FileWriter;
import java.io.IOException;
import java.util.ArrayList;

import javax.swing.JFileChooser;

/*
 * Purpose: This class handles both file reading and file writing
 * 
 * Create new file
 * Write to file in append mode only or overwrite mode
 * Buffered reading and writing for performance
 * 
 */

public class FileHandler {
	/** The writer. */
	protected BufferedWriter writer;
	
	/** The reader. */
	protected BufferedReader reader;
	
	/** The filename. */
	private String filename;
	
	/** The root directory. */
	private String rootDirectory;
	
	/** The newline. */
	protected String newline;
	
	/** The file. */
	protected File file;
	
	// Use user home directory as the rootDirectory
	/**
	 * Instantiates a new file handler.
	 *
	 * @param filename the filename
	 */
	public FileHandler(String filename) {
		this.filename = filename;
		this.rootDirectory = new JFileChooser().getFileSystemView().getDefaultDirectory().toString() + "\\";
		newline = System.getProperty("line.separator");
	}
	
	
	/**
	 * Instantiates a new file handler.
	 *
	 * @param filename the filename
	 * @param rootDirectory the root directory
	 */
	public FileHandler (String filename, String rootDirectory) {
		this.filename = filename;
		this.rootDirectory = rootDirectory;
		newline = System.getProperty("line.separator");
	}
	
	
	/**
	 * Close.
	 */
	public void close() {
		try {
			if (writer != null) {
				writer.close();
			}
			if (reader != null) {
				reader.close();
			}
		} catch (IOException e) {
			// Do nothing, close failed :/
		}
	}
	
	
	/**
	 * Create the file supplied if it does not already exist
	 *
	 * @param appendMode the append mode
	 * @return true, if successful
	 */
	public boolean createFileIfNotExists() {
		try {
			file = new File(rootDirectory + filename);
			if (!file.exists()) {
				file.createNewFile();
			}
			if (!file.canWrite() || !file.canRead()) {
				throw new IOException("Can't read and/or write to file at " + file.getAbsolutePath());
			}
		}
		catch (IOException e) {
			print("[FAIL] (createFileIfNotExists)" + e.getMessage());
			return false;
		}
		return true;
	}
	
	
	public boolean setupWriter(boolean appendMode) {
		try {
			writer = new BufferedWriter(new FileWriter(file.getAbsolutePath(), appendMode));
			return true;
		} catch (IOException e) {
			print("[FAIL] (setupWriter)" + e.getMessage());
		}
		return false;
	}
	
	
	public boolean setupReader() {
		try {
			reader = new BufferedReader(new FileReader(file.getAbsolutePath()));
			return true;
		} catch (FileNotFoundException e) {
			print("[FAIL] (setupReader)" + e.getMessage());
		}
		return false;
	}
	
	
	/**
	 * Gets the file.
	 *
	 * @return the file
	 */
	public String getFile() {
		return rootDirectory + filename;
	}
	
	
	/**
	 * Gets the filename.
	 *
	 * @return the filename
	 */
	public String getFilename() {
		return filename;
	}
	
	
	/**
	 * Gets the root directory.
	 *
	 * @return the root directory
	 */
	public String getRootDirectory(){
		return rootDirectory;
	}
	
	
	/**
	 * Return the current timestamp for filewriting
	 *
	 * @return the timestamp
	 */
	protected String getTimestamp() {
		return String.valueOf(new java.util.Date().getTime() / 1000); // getTime returns milliseconds -> strip them
	}
	
	
	/**
	 * Print content to console
	 *
	 * @param content the content
	 */
	public void print (String content) {
		System.out.println("[PulsecheckScanner] " + content);
	}
	
	
	/**
	 * Print content to console
	 *
	 * @param content the content
	 */
	public void print (int content) {
		System.out.println("[PulsecheckScanner] " + content);
	}
	
	/**
	 * Print content to console
	 *
	 * @param content the content
	 */
	public void print (float content) {
		System.out.println("[PulsecheckScanner] " + content);
	}
	
	
	/**
	 * Print content to console
	 *
	 * @param content the content
	 */
	public void print (String[] content) {
		int length = content.length;
		for (int i = 0; i < length; i++) {
			System.out.println("[PulsecheckScanner] " + content[i]);
		}
	}
	
	
	/**
	 * Print content to console
	 *
	 * @param content the content
	 */
	public void print (double content) {
		System.out.println("[PulsecheckScanner] " + content);
	}
	
	
	/**
	 * Print content to console
	 *
	 * @param content the content
	 */
	public void print (Object content) {
		System.out.println("[PulsecheckScanner] " + content.toString());
	}
	
	
	/**
	 * Attempt to read in the files into an array
	 *
	 * @return the string[]
	 * @throws IOException Signals that an I/O exception has occurred.
	 */
	public String[] readFile() throws IOException {
		ArrayList<String> lines = new ArrayList<>();
		try {
			String line;
			while ((line = reader.readLine()) != null) {
				print(line);
				lines.add(line);
			}
		}
		catch (IOException e) {
			print("[FAIL] (readFile) Could not read file");
			throw new IOException("Could not read file - " + e.getMessage());
		}
		if (lines.size() < 1) {
			return null;
		}
		String[] fileLines = new String[lines.size()];
		return lines.toArray(fileLines);
	}
	
	
	/**
	 * Write.
	 *
	 * @param content the content
	 * @return true, if successful
	 */
	public boolean write(String content) {
		try {
			writer.write(content + newline);
		}
		catch(IOException e) {
			return false;
		}
		return true;
	}
	
}
