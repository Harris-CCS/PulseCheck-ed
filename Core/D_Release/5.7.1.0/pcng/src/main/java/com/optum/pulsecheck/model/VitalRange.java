package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by zsyed1 on 3/20/15.
 */

@XmlRootElement
public class VitalRange {

    private int id;
    private VitalType type;
    private VitalRangeType rangeType;
    private int ageStart;
    private int ageEnd;
    private double value;
    private int site;


    public VitalRange() {

    }

    public int getId() {
        return id;
    }

    public void setId(int id) {
        this.id = id;
    }

    public VitalType getType() {
        return type;
    }

    public void setType(VitalType type) {
        this.type = type;
    }

    public VitalRangeType getRangeType() {
        return rangeType;
    }

    public void setRangeType(VitalRangeType rangeType) {
        this.rangeType = rangeType;
    }

    public int getAgeStart() {
        return ageStart;
    }

    public void setAgeStart(int ageStart) {
        this.ageStart = ageStart;
    }

    public int getAgeEnd() {
        return ageEnd;
    }

    public void setAgeEnd(int ageEnd) {
        this.ageEnd = ageEnd;
    }

    public double getValue() {
        return value;
    }

    public void setValue(double value) {
        this.value = value;
    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }
}
