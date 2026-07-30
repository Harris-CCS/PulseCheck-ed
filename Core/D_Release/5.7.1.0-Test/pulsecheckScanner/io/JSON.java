package io;

import org.json.simple.JSONArray;
import org.json.simple.JSONObject;
import org.json.simple.parser.JSONParser;
import org.json.simple.parser.ParseException;

import exceptions.PulsecheckException;

public class JSON {
	private JSONParser parser;
	private String json;
	private JSONObject jsonObject;
	
	public JSON(String json) throws ParseException, PulsecheckException {
		parser = new JSONParser();
		this.json = json;
		parse();
	}
	
	
	protected void parse() throws ParseException, PulsecheckException {
		try {
			jsonObject = (JSONObject) parser.parse(this.json);
			if (jsonObject == null) {
				throw new PulsecheckException("JSON object returned is null", PulsecheckException.JSON_PARSE_ERROR);
			}
		} catch (ParseException e) {
			Logger.instance().log(e.getMessage());
			Logger.instance().debug(e.getMessage());
			throw e;
		}
	}
	
	
	public JSONObject getJSONObject() {
		return this.jsonObject;
	}
	
	
	public Object get(String key) {
		return this.jsonObject.get(key);
	}
	
	
	public boolean getBoolean(String key) {
		return Boolean.valueOf( jsonObject.get(key).toString() );
	}
	
	
	public String getString(String key) {
		return (String) jsonObject.get(key);
	}
	
	public JSONArray getArray(String key) {
		return (JSONArray) jsonObject.get(key);
	}
	
}
