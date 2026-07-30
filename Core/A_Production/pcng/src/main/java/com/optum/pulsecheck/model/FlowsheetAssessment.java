package com.optum.pulsecheck.model;

import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class FlowsheetAssessment {

	public static final String STATUS_ACTIVE = "A";
	public static final String STATUS_INACTIVE = "I";
	
	public static enum History {
		NONE, FULL, SUMMARY, MODIFIED
	}

    private int id;
    private String name;
    private int site;
    private String measurements;
    private int position;
    private String status;
    private User modifiedUser;
    private String modifiedDate;
    private User createdUser;
    private String createdDate;
    private List<FlowsheetAssessment> history;

    public FlowsheetAssessment() {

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

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    public String getMeasurements() {
    	return measurements;
    }
    
    public void setMeasurements(String measurements) {
    	this.measurements = measurements;
    }

    public int getPosition() {
        return position;
    }

    public void setPosition(int position) {
        this.position = position;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public User getModifiedUser() {
        return modifiedUser;
    }

    public void setModifiedUser(User modifiedUser) {
        this.modifiedUser = modifiedUser;
    }

    public String getModifiedDate() {
        return modifiedDate;
    }

    public void setModifiedDate(String modifiedDate) {
        this.modifiedDate = modifiedDate;
    }

	public User getCreatedUser() {
		return createdUser;
	}

	public void setCreatedUser(User createdUser) {
		this.createdUser = createdUser;
	}

	public String getCreatedDate() {
		return createdDate;
	}

	public void setCreatedDate(String createdDate) {
		this.createdDate = createdDate;
	}

	public List<FlowsheetAssessment> getHistory() {
		return history;
	}

	public void setHistory(List<FlowsheetAssessment> history) {
		this.history = history;
	}

}
