package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;
import java.util.List;

/**
 * Created by zsyed1 on 1/6/15.
 */
@XmlRootElement
public class PreferredDiagnosis {

    private int id;
    private String code;
    private String name;
    private String alternateName;
    private CodeSystem codeSystem;
    private String snomed;



    public String getSnomed() {
        return snomed;
    }

    public void setSnomed(String snomed) {
        this.snomed = snomed;
    }

    public PreferredDiagnosis() {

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

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }


    public String getAlternateName() {
        return alternateName;
    }

    public void setAlternateName(String alternateName) {
        this.alternateName = alternateName;
    }

    public CodeSystem getCodeSystem() {
        return codeSystem;
    }

    public void setCodeSystem(CodeSystem codeSystem) {
        this.codeSystem = codeSystem;
    }

    // Build a comma, tab, or other delimited representation of this object
    public String toCSV(String delimiter, List<CodeSystem> codeSystems) {

        StringBuilder csv = new StringBuilder();

        convertNullDataToEmptyStrings();

        csv.append(code).append(delimiter)
           .append(name).append(delimiter)
           .append(getCodeSystemDisplay(codeSystems)).append(delimiter)
            .append(snomed).append("\n");

        return csv.toString();
    }

    // Instead of showing 'null' in the extracts, convert to empty string
    private void convertNullDataToEmptyStrings() {
        if (snomed == null) {
            snomed = "";
        }
    }

    private String getCodeSystemDisplay(List<CodeSystem> codeSystems) {
        for (CodeSystem cs : codeSystems) {
            if (cs.getId() == codeSystem.getId()) {
                return cs.getDisplay();
            }
        }

        return "";
    }

}
