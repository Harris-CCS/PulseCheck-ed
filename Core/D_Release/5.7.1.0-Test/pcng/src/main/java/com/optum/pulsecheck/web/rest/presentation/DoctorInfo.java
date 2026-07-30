package com.optum.pulsecheck.web.rest.presentation;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class DoctorInfo {
	private String name;
	private int id;

	public DoctorInfo(String name, int id) {
		this.name = name;
		this.id = id;
	}

	public DoctorInfo() {

	}

	public String getName() {
		return name;
	}

	public void setName(String name) {
		this.name = name;
	}

	public int getId() {
		return id;
	}

	public void setId(int id) {
		this.id = id;
	}
}

