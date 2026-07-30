package com.optum.pulsecheck.model;

public class DrugAdminCategory extends Drug{

	private String cat;
	private String cls;

	public DrugAdminCategory(String name, String cat, String cls) {
		super(name);
		this.cat = cat;
		this.cls = cls;
	}

	public String getCat() {
		return cat;
	}

	public void setCat(String cat) {
		this.cat = cat;
	}

	public String getCls() {
		return cls;
	}

	public void setCls(String cls) {
		this.cls = cls;
	}

}
