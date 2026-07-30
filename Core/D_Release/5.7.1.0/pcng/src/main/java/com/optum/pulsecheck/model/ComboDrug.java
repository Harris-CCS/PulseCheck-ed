package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class ComboDrug {
	private String drug;
	private int combo;
	private String[] comboInfo;
	
	public ComboDrug() {
		this.drug = "";
		this.combo = 0;
		this.comboInfo = new String[0];
	}
	
	public ComboDrug(String drug, int combo, String[] comboInfo) {
		this.drug = drug;
		this.combo = combo;
		this.comboInfo = comboInfo;
	}
	
	public String getDrug() {
		return drug;
	}
	
	public void setDrug(String drug) {
		this.drug = drug;
	}
	
	public int getcombo() {
		return combo;
	}
	
	public void setcombo(int combo) {
		this.combo = combo;
	}
	
	public String[] getcomboInfo() {
		return comboInfo;
	}
	
	public void setcomboInfo(String[] comboInfo) {
		this.comboInfo = comboInfo;
	}
}
