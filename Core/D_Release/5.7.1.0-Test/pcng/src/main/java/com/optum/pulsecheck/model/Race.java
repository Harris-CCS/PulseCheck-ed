package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by jhoos on 4/16/18.
 */
@XmlRootElement
public class Race {
    private int    site;
    private String code;
    private String status;
    private String description;
    private String alternateCode;
	private String standardCode;
	private String standardDescription;
    private String OMB;

    public Race() {

    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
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

    public String getOMB() {
        return OMB;
    }

    public void setOMB(String omb) {
        this.OMB = omb;
    }
}
