package com.optum.pulsecheck.model;

public class DrugAdmin extends Drug{

  public static final String OP_FIND = "F";
  public static final String OP_ADD = "A";

	private String dose;
	private String unit;
	private String route;
	private String sched;
	private String mnemonic;
	
	public DrugAdmin(String name, String altName, String ndc,
			String dose, String unit, String route, String sched, String mnemonic) {
		super(name);
		setAltName(altName);
		setNdc(ndc);
		this.dose = dose;
		this.unit = unit;
		this.route = route;
		this.sched = sched;
		this.mnemonic = mnemonic;
	}

	public String getDose() {
		return dose;
	}

	public void setDose(String dose) {
		this.dose = dose;
	}

	public String getUnit() {
		return unit;
	}

	public void setUnit(String unit) {
		this.unit = unit;
	}

	public String getRoute() {
		return route;
	}

	public void setRoute(String route) {
		this.route = route;
	}

	public String getSched() {
		return sched;
	}

	public void setSched(String sched) {
		this.sched = sched;
	}

	public String getMnemonic() {
		return mnemonic;
	}

	public void setMnemonic(String mnemonic) {
		this.mnemonic = mnemonic;
	}

}
