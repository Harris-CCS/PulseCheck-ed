package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class Service {
	private int id;
	private String name;
	private String status;
	private int siteId;
	private String face;
	private String code;

	public Service(int id, String name, String status, int siteId,
			String face, String code) {
		this.id = id;
		this.name = name;
		this.status = status;
		this.siteId = siteId;
		this.face = face;
		this.code = code;
	}

	public Service() {

	}

	public int getId() {
		return id;
	}

	public void setId(int id) {
		this.id = id;
	}

	public String getName() {
		return name;
	}

	public void setName(String name) {
		this.name = name;
	}

	public String getStatus() {
		return status;
	}

	public void setStatus(String status) {
		this.status = status;
	}

	public int getSiteId() {
		return siteId;
	}

	public void setSiteId(int siteId) {
		this.siteId = siteId;
	}

	public String getFace() {
		return face;
	}

	public void setFace(String face) {
		this.face = face;
	}

	public String getCode() {
		return code;
	}

	public void setCode(String code) {
		this.code = code;
	}
	
}
