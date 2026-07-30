package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by zsyed1 on 2/17/15.
 */
@XmlRootElement
public class Snomed {

    private String code;
    private String snomed;
    private int codeSystem;


    public Snomed() {

    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getSnomed() {
        return snomed;
    }

    public void setSnomed(String snomed) {
        this.snomed = snomed;
    }

    public int getCodeSystem() {
        return codeSystem;
    }

    public void setCodeSystem(int codeSystem) {
        this.codeSystem = codeSystem;
    }
}
