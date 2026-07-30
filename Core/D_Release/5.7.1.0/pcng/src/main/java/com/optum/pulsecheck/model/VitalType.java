package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

/**
 * Created by zsyed1 on 3/20/15.
 */

@XmlRootElement
public class VitalType {

    private int id;
    private String name;
    private int position;

    public VitalType() {}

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

    public int getPosition() {
        return position;
    }

    public void setPosition(int position) {
        this.position = position;
    }
}
