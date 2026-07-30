package com.optum.pulsecheck.web.rest.presentation;

import java.util.ArrayList;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class DoctorList {
	private ArrayList<DoctorInfo> drs;
	private ArrayList<DoctorInfo> drsoo;

	public DoctorList(ArrayList<DoctorInfo> drs, ArrayList<DoctorInfo> drsoo) {
		this.drs = drs;
		this.drsoo = drsoo;
	}

	public DoctorList() {

	}

	public ArrayList<DoctorInfo> getDrs() {
		return drs;
	}

	public void setDrs(ArrayList<DoctorInfo> drs) {
		this.drs = drs;
	}

	public ArrayList<DoctorInfo> getDrsoo() {
		return drsoo;
	}

	public void setDrsoo(ArrayList<DoctorInfo> drsoo) {
		this.drsoo = drsoo;
	}
}
