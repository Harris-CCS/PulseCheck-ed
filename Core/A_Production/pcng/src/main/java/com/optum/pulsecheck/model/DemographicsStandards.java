package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by jhoos on 4/26/18.
 */
@XmlRootElement
public class DemographicsStandards {

    public static final String RACE = "R";
    public static final String ETHNICITY = "EC";
    public static final String GENDER_IDENTITY = "GI";
    public static final String SEXUAL_ORIENTATION = "SX";
    public static final String STATUS_ACTIVE = "A";
    public static final String STATUS_INACTIVE = "I";

	private int    id;
    private String type;
    private String code;
    private String description;
    private String altcode;
	private int    site;
	private String status;
	private String demo_description;
	private String[] demo_descriptions;

    public DemographicsStandards() {

    }

    public int getId() {
        return id;
    }

    public void setId(int id) {
        this.id = id;
    }

    public String getType() {
        return type;
    }

    public void setType(String type) {
        this.type = type;
    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }

    public String getAltCode() {
        return altcode;
    }

    public void setAltCode(String altcode) {
        this.altcode = altcode;
    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

	public String getDemoDescription() {
		return demo_description;
	}
	
	public void setDemoDescription(String demo_description) {
		this.demo_description = demo_description;
	}

	public String[] getDemoDescriptions() {
		return demo_descriptions;
	}
	
	public void setDemoDescriptions(String[] demo_descriptions) {
		this.demo_descriptions = demo_descriptions;
	}
}
