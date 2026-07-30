package com.optum.pulsecheck.dao;

import java.util.ArrayList;
import java.util.List;

public class ResultsOptions {
	
	private int limit;
	private List<ResultsSort> sorts;
    private List<ResultsFilter> filters;
	
	public ResultsOptions() {
		sorts = new ArrayList<>();
        filters = new ArrayList<>();
	}
	
	public ResultsOptions(int limit, List<ResultsSort> sorts) {
		this.limit = limit;
		this.sorts = sorts;
	}

	public int getLimit() {
		return limit;
	}

	public void setLimit(int limit) {
		this.limit = limit;
	}

	public List<ResultsSort> getSorts() {
		return sorts;
	}

	public void setSorts(List<ResultsSort> sorts) {
		this.sorts = sorts;
	}

    public void setFilters(List<ResultsFilter> filters) { this.filters = filters; }

    public List<ResultsFilter> getFilters() { return filters; }
	
}
