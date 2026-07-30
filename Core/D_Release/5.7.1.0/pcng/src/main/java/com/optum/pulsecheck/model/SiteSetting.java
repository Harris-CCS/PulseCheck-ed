package com.optum.pulsecheck.model;

/**
 * Created by zsyed1 on 12/12/14.
 */
public class SiteSetting {

    private String key;
    private String value;
    private int site;

    public SiteSetting(){
        site = 0; // Default to site 0 (This means the setting is global across all sites)
    }

    public SiteSetting(String key, String value, int site)  {
        this.key = key;
        this.value = value;
        this.site = site;
    }

    public int getSite() {
        return site;
    }

    public void setSite(int site) {
        this.site = site;
    }

    public String getKey() {
        return key;
    }

    public void setKey(String key) {
        this.key = key;
    }

    public String getValue() {
        return value;
    }

    public void setValue(String value) {
        this.value = value;
    }
}
