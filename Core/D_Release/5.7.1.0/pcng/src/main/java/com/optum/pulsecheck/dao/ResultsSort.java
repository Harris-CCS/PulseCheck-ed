package com.optum.pulsecheck.dao;

public class ResultsSort {
	
	public class Order {
		public static final String ASCENDING = "ASC";
		public static final String DESCENDING = "DESC";
	}
	
	private String field;
	private String order;
	
	public ResultsSort() {
		order = Order.DESCENDING;
	}
	
	public ResultsSort(String field, String order) {
		this.field = field;
		this.order = order;
	}

	public String getField() {
		return field;
	}

	public void setField(String field) {
		this.field = field;
	}

	public String getOrder() {
		return order;
	}

	public void setOrder(String order) {
		this.order = order;
	}

}
