package io;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;

/**
 * The Class UserPreferences.
 * 
 * @author zsyed
 */
public class UserPreferences extends FileHandler{
	/** The preferences. */
	private Map<String, String> preferences;
	
	/**
	 * Instantiates a new user preferences.
	 *
	 * @param filename the filename
	 */
	public UserPreferences(String filename) {
		super(filename);
		init();
	}
	
	
	/**
	 * init method
	 */
	private void init() {
		createFileIfNotExists();
		setupReader();
		preferences = new HashMap<String, String>();
		try {
			String[] lines = readFile(); 
			if (lines == null) {
				return;
			}
			for(String line : lines) {
				// Allow for comments or sections in the preference file
				if (line.startsWith("--") || line.startsWith("#")){
					continue;
				}
				String[] pieces = line.split("=");
				// value=key, key can be empty -- skip lines with more than 1 equals sign
				if (pieces.length > 2 || pieces.length < 1 ) {
					continue;
				}
				preferences.put(pieces[0], pieces.length == 2 ? pieces[1] : "");
			}
		}
		catch (IOException e) {
			print(getTimestamp() + " Could not read file.");
		} finally {
			setupWriter(false); // Overwrite mode, not append mode
		}
	}
	
	
	/**
	 * Return the value of the supplied key if it exists, null otherwise
	 *
	 * @param key the preference name
	 * @return the value of the preference, or NULL if DNE
	 */
	public String get(String key) {
		if (preferences.containsKey(key)){
			return preferences.get(key);
		}
		return null;
	}
	
	
	/**
	 * Set the user preference to be saved in the preference file
	 *
	 * @param key the preference name
	 * @param value the preference value
	 */
	public void set(String key, String value) {
		preferences.put(key, value);
	}
	
	
	/**
	 * Save the user preferences to a local file on disk in a key=value format
	 */
	public void save() {
		for(Map.Entry<String, String> preference : preferences.entrySet()) {
			write(preference.getKey() + "=" + preference.getValue());
		}
	}
}
