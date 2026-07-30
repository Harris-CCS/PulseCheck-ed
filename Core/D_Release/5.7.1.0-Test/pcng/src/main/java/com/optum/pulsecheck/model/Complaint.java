package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;
import java.sql.Date;
import java.util.List;

@XmlRootElement
public class Complaint {
	
	public static final String STATUS_ACTIVE = "A";
	public static final String STATUS_INACTIVE = "I";
	public static final String STATUS_HIGH_RISK = "Z";
	public static final String STATUS_RED = "R";
	public static final String STATUS_YELLOW = "Y";
	public static final String STATUS_GREEN = "G";
	public static final String STATUS_BLUE = "B";
	public static final String STATUS_PURPLE = "P";
	
	private int id;
	private String name;
	private String status;
    private int site;
    private int userAdd;
    private String drsAddFirst;
    private String drsAddLast;
    private String drsChgFirst;
    private String drsChgLast;
    private int userChange;
    private String dateAdd;
    private String dateChange;
    private List<ComplaintCode> codes;


	public Complaint() {
		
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

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    public int getUserAdd() {
        return userAdd;
    }

    public void setUserAdd(int userAdd) {
        this.userAdd = userAdd;
    }

    public int getUserChange() {
        return userChange;
    }

    public void setUserChange(int userChange) {
        this.userChange = userChange;
    }

    public String getDateAdd() {
        return dateAdd;
    }

    public void setDateAdd(String dateAdd) {
        this.dateAdd = dateAdd;
    }

    public String getDateChange() {
        return dateChange;
    }

    public void setDateChange(String dateChange) {
        this.dateChange = dateChange;
    }

    public String getDrsAddFirst() {
        return drsAddFirst;
    }

    public void setDrsAddFirst(String drsAddFirst) {
        this.drsAddFirst = drsAddFirst;
    }

    public String getDrsAddLast() {
        return drsAddLast;
    }

    public void setDrsAddLast(String drsAddLast) {
        this.drsAddLast = drsAddLast;
    }

    public String getDrsChgFirst() {
        return drsChgFirst;
    }

    public void setDrsChgFirst(String drsChgFirst) {
        this.drsChgFirst = drsChgFirst;
    }

    public String getDrsChgLast() {
        return drsChgLast;
    }

    public void setDrsChgLast(String drsChgLast) {
        this.drsChgLast = drsChgLast;
    }

    public List<ComplaintCode> getCodes() {
        return codes;
    }

    public void setCodes(List<ComplaintCode> codes) {
        this.codes = codes;
    }


    public String getCodeByCodeSystem(int codeSystem) {
        for (ComplaintCode code : codes) {
            if (code.getCodeSystem().getId() == codeSystem) {
                return code.getCode();
            }
        }

        return null;
    }
}
