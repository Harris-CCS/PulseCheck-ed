package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;
import java.util.List;

/**
 * Created by jhoos on 6/7/17.
 */
@XmlRootElement(name="NACRSCodeSet")
public class NACRSCodeSet {

    public static final String STATUS_ACTIVE = "A";
    public static final String STATUS_INACTIVE = "I";

    private int id;
    private String code;
    private String complaint;
    private String status;

    public NACRSCodeSet() {

    }

    public int getId() {
        return id;
    }

    public void setId(int id) {
        this.id = id;
    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getComplaint() {
        return complaint;
    }

    public void setComplaint(String complaint) {
        this.complaint = complaint;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

}
