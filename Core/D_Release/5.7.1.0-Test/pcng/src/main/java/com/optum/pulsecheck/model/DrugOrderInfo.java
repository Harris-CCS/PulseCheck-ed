package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class DrugOrderInfo {
	private String orderId;
	private String dose;
	private String doseUnits;
	private String unit;
	private String unitName;
	private String frequency;
	private String frequencyName;
	private String route;	
	private String routeName;
	
	private static String NONE = "-- None available --";

	public DrugOrderInfo() {
		
	}
	
	public String getDose() {
		return dose;
	}

	public void setDose(String dose) {
		dose = dose.indexOf(".") < 0 ? dose : dose.replaceAll("0*$", "").replaceAll("\\.$", "");
		this.dose = dose;
		this.setDoseUnits(dose + " " + unitName);
	}

	public String getUnit() {
		return unit;
	}

	public void setUnit(String unit) {
		unit = unit.trim();
		this.unit = unit;
	}
	
	public String getUnitName() {
		return unitName;
	}

	public void setUnitName(String unitName) {
		unitName = unitName.trim();
		this.unitName = unitName;
		this.setDoseUnits(dose + " " + unitName);
	}

	public void setDoseUnits(String doseUnits) {
		this.doseUnits = doseUnits;
	}
	
	public String getDoseUnits() {
		return doseUnits;
	}
	
	public String getFrequency() {
		return frequency;
	}

	public void setFrequency(String frequency) {
		frequency = frequency.trim();
		this.frequency = frequency;
	}

	public String getFrequencyName() {
		return frequencyName;
	}

	public void setFrequencyName(String frequencyName) {
		frequencyName = frequencyName.trim();
		this.frequencyName = frequencyName;
	}
	
	public String getRoute() {
		return route;
	}

	public void setRoute(String route) {
		route = route.trim();
		this.route = route;
	}
	
	public String getRouteName() {
		return routeName;
	}

	public void setRouteName(String routeName) {
		routeName = routeName.trim();
		this.routeName = routeName;
	}

	public String getOrderId() {
		return orderId;
	}

	public void setOrderId(String orderId) {
		this.orderId = orderId;
	}
	
	public static DrugOrderInfo noneAvailable() {
		DrugOrderInfo empty = new DrugOrderInfo();
		empty.dose = "";
		empty.doseUnits = NONE;
		empty.unit = "";
		empty.unitName = "";
		empty.frequencyName = NONE;
		empty.frequency = "";
		empty.route = "";
		empty.routeName = "";
		
		return empty;
	}
}

