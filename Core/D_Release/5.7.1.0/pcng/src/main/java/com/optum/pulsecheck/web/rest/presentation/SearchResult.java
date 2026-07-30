package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class SearchResult {
	
	private String key;
	private String value;
	private String meta;
	
	public SearchResult(String key, String value, String meta) {
		this.key = key;
		this.value = value;
		this.meta = meta;
	}
	
	public SearchResult() {
		
	}

	public String getKey() {
		return key;
	}

	public void setKey(String key) {
		this.key = key;
	}

	public String getValue() {
		return value;
	}

	public void setValue(String value) {
		this.value = value;
	}

	public String getMeta() {
		return meta;
	}

	public void setMeta(String meta) {
		this.meta = meta;
	}
	
}
