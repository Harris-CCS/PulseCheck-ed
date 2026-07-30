package com.optum.pulsecheck.model;
import javax.xml.bind.annotation.XmlRootElement;


/**
 * Created by zsyed1 on 12/4/14.
 */
@XmlRootElement
public class CustomDiagnosis {

    private String code;
    private String type = "I";
    private String name;
    private String status = "A";
    private String valid = "";
    private int code_system = 21;
    private String alternate_name = "";

    public CustomDiagnosis(){
    }

    public CustomDiagnosis(String name, String alternate_name) {
        this.name = name;
        this.alternate_name = alternate_name;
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

    public int getCodeSystem() {
        return code_system;
    }

    public void setCodeSystem(int code_system) {
        this.code_system = code_system;
    }

    public String getAlternateName() {
        return alternate_name;
    }

    public void setAlternateName(String alternate_name) {
        this.alternate_name = alternate_name;
    }

    public String getValid() { return valid; }

    public void setValid(String valid) { this.valid = valid; }

    public String toCSV(String delimiter) {
        StringBuilder csv = new StringBuilder();

        csv.append(code).append(delimiter)
           .append(name).append(delimiter)
           .append(status)
           .append("\n");

        return csv.toString();
    }

}
