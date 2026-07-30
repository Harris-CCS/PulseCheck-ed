package com.optum.pulsecheck.dao;

/**
 * Created by zsyed1 on 12/11/14.
 */
public class ResultsFilter {

    public static final String ACTIVE = "A";
    public static final String INACTIVE = "I";

    private String field;
    private String filter;

    public ResultsFilter() {
        filter = ACTIVE;
    }

    public void setField(String field) {
        this.field = field;
    }

    public String getField() {
        return field;
    }

    public void setFilter(String filter) {
        this.filter = filter;
    }

    public String getFilter() {
        return filter;
    }

}
