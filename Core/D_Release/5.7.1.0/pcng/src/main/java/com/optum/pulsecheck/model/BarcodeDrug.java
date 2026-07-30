package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class BarcodeDrug {
	private String drug;
	private String barcode;

	public BarcodeDrug() {
		this.drug = "";
		this.barcode = "";
	}
	
	public BarcodeDrug(String drug, String barcode) {
		this.drug = drug;
		this.barcode = barcode;
	}
	
	public String getDrug() {
		return drug;
	}
	
	public void setDrug(String drug) {
		this.drug = drug;
	}
	
	public String getbarcode() {
		return barcode;
	}
	
	public void setbarcode(String barcode) {
		this.barcode = barcode;
	}
}
