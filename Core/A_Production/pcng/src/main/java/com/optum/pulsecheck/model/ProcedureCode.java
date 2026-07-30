package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ProcedureCode {

	private String code;
	private String name;
	
	public ProcedureCode(String code, String name) {
		this.code = code;
		this.name = name;
	}
	public ProcedureCode() {
	}
	
	public String getCode() {
		return code;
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

}
