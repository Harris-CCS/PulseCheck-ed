package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by jhoos on 4/16/18.
 */
@XmlRootElement
public class Demographics {

    public static final String RACE = "R";
    public static final String ETHNICITY = "EC";
    public static final String GENDER_IDENTITY = "GI";
    public static final String SEXUAL_ORIENTATION = "SX";
    public static final String STATUS_ACTIVE = "A";
    public static final String STATUS_INACTIVE = "I";

    private String type;
    private int    site;
	private String id;
    private String code;
    private String status;
	private int position;
    private String description;
    private String alternateCode;
	private String standardCode;
	private String standardDescription;

    public Demographics() {

    }

    public String getType() {
        return type;
    }

    public void setType(String type) {
        this.type = type;
    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    public String getId() {
        return id;
    }

    public void setId(String id) {
        this.id = id;
    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

	public int getPosition() {
		return position;
	}

	public void setPosition(int position) {
		this.position = position;
	}

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }

    public String getAlternateCode() {
        return alternateCode;
    }

    public void setAlternateCode(String alternateCode) {
        this.alternateCode = alternateCode;
    }

    public String getStandardCode() {
        return standardCode;
    }

    public void setStandardCode(String standardCode) {
        this.standardCode = standardCode;
    }

    public String getStandardDescription() {
        return standardDescription;
    }

    public void setStandardDescription(String standardDescription) {
        this.standardDescription = standardDescription;
    }
}
