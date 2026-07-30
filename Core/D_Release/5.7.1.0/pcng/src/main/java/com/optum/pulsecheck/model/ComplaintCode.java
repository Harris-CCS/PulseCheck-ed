package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by zsyed1 on 2/4/15.
 */
@XmlRootElement
public class ComplaintCode {

    private int id;
    private int complaintId;
    private CodeSystem codeSystem;
    private int site;
    private String code;


    public ComplaintCode(){

    }

    public ComplaintCode(String code) {
        this.code = code;
    }

    public ComplaintCode(String code, int complaintId) {
        this.code = code;
        this.complaintId = complaintId;
    }

    public int getId() {
        return id;
    }

    public void setId(int id) {
        this.id = id;
    }

    public int getComplaintId() {
        return complaintId;
    }

    public void setComplaintId(int complaintId) {
        this.complaintId = complaintId;
    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public CodeSystem getCodeSystem() {
        return codeSystem;
    }

    public void setCodeSystem(CodeSystem codeSystem) {
        this.codeSystem = codeSystem;
    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    // Needed to override hashCode for overriding equals (java contract)
    //   Hash code normally returns the memory address of the object so we will return the complaint id instead
    public int hashCode() {
        return complaintId;
    }


    public boolean equals(Object o) {

        ComplaintCode code = (ComplaintCode)o;


        if (!this.code.equalsIgnoreCase(code.getCode())) {
            return false;
        }

        if (this.complaintId != code.getComplaintId()) {
            return false;
        }

        if (this.codeSystem.getId() != code.getCodeSystem().getId()) {
            return false;
        }

        return true;

    }


}
