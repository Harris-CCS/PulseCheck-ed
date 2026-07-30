package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class DiagnosisCode {
	
	public static enum Type {
		ICD9, ICD10, ICD10_CANADIAN, SNOMED, CUSTOM_DIAGNOSIS
	}

	private String code;
	private String name;
	private Type type;

	public DiagnosisCode(String code, String name, Type type) {
            this.code = code; // So supersearch will treat as a string and not a decimal number.  Colon must be removed by recipient.
		this.name = name;
		this.type = type;
	}
	
	public DiagnosisCode() {
		
	}

	public String getCode() {
            return code + " "; // So string will be treated as a string and not converted to a decimal number.  Space must be removed by recipient.
	}

	public void setCode(String code) {
		this.code = code;
	}

	public String getName() {
		return name;
	}

	public void setName(String name) {
		this.name = name;
	}

	public Type getType() {
		return type;
	}

	public void setType(Type type) {
		this.type = type;
	}
	
}
