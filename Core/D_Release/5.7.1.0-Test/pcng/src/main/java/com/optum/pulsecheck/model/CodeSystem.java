package com.optum.pulsecheck.model;

/**
 * Created by zsyed1 on 1/7/15.
 */
public class CodeSystem {

    public static final int ICD9 = 1;
    public static final int ICD10 = 2;
    public static final int SNOMED = 3;

    public static final int ICD9_PROCEDURE = 4;
    public static final int ICD10_PROCEDURE = 5;
    public static final int CPT4 = 6;

    public static final int ICD10CA = 7; // ICD 10 Canada
    public static final int RXNORM = 8;

    public static final int CUSTOM_DIAGNOSIS = 21;
	
    private int id;
    private String name;
    private String oid;
    private String display;

    public CodeSystem() {

    }

    public CodeSystem(int id) {
        this.id = id;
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

    public String getOid() {
        return oid;
    }

    public void setOid(String oid) {
        this.oid = oid;
    }

    public String getDisplay() {
        return display;
    }

    public void setDisplay(String display) {
        this.display = display;
    }

}
