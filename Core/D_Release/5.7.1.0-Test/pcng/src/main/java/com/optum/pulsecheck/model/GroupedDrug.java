package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class GroupedDrug {
	private String drug;
	private int group;
	private String groupInfo;
	private int groupId;
	
	public GroupedDrug() {
		this.drug = "";
		this.group = 0;
		this.groupInfo = "";
		this.groupId = 0;
	}
	
	public GroupedDrug(String drug, int group, String groupInfo, int groupId) {
		this.drug = drug;
		this.group = group;
		this.groupInfo = groupInfo;
		this.groupId = groupId;
	}
	
	public String getDrug() {
		return drug;
	}
	
	public void setDrug(String drug) {
		this.drug = drug;
	}
	
	public int getGroup() {
		return group;
	}
	
	public void setGroup(int group) {
		this.group = group;
	}
	
	public String getgroupInfo() {
		return groupInfo;
	}
	
	public void setgroupInfo(String groupInfo) {
		this.groupInfo = groupInfo;
	}
	
	public int getgroupId() {
		return groupId;
	}
	
	public void setgroupId(int groupId) {
		this.groupId = groupId;
	}
}
