package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;
import java.util.List;

/**
 * Created by zsyed1 on 2/19/15.
 */
@XmlRootElement
public class VitalSign {

    private int id;
    private String name;
    private String code;
    private int site;
    private int enabled;
    private List<VitalAttribute> attributes;

    public VitalSign() {}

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

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    public int getEnabled() {
        return enabled;
    }

    public void setEnabled(int enabled) {
        this.enabled = enabled;
    }

    public List<VitalAttribute> getAttributes() {
        return attributes;
    }

    public void setAttributes(List<VitalAttribute> attributes) {
        this.attributes = attributes;
    }
}
