package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by zsyed1 on 1/9/15.
 */
@XmlRootElement
public class ICD {

    private String code;
    private String type;
    private String name;
    private String status;
    private String valid;
    private CodeSystem codeSystem;
    private String alternateName;


    public ICD() {

    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getType() {
        return type;
    }

    public void setType(String type) {
        this.type = type;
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

    public String getValid() {
        return valid;
    }

    public void setValid(String valid) {
        this.valid = valid;
    }

    public CodeSystem getCodeSystem() {
        return codeSystem;
    }

    public void setCodeSystem(CodeSystem code_system) {
        this.codeSystem = code_system;
    }

    public String getAlternateName() {
        return alternateName;
    }

    public void setAlternateName(String alternate_name) {
        this.alternateName = alternate_name;
    }

}