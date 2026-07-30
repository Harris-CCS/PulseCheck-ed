package com.optum.pulsecheck.model;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class MedicationIndicationList {

	private int id;
	private int site;
	private int subcat;
	private User modifiedUser;
	private String modifiedDate;

	public MedicationIndicationList() {
	}

	public MedicationIndicationList(int id, int site, int subcat, User modifiedUser, String modifiedDate) {
		this.id = id;
		this.site = site;
		this.subcat = subcat;
		this.modifiedUser = modifiedUser;
		this.modifiedDate = modifiedDate;
	}

	public MedicationIndicationList(MedicationIndicationList oldMedicationIndicationList) {
		this.id = oldMedicationIndicationList.id;
		this.site = oldMedicationIndicationList.site;
		this.subcat = oldMedicationIndicationList.subcat;
		this.modifiedUser = oldMedicationIndicationList.modifiedUser;
		this.modifiedDate = oldMedicationIndicationList.modifiedDate;
	}

	public int getId() {
		return id;
	}

	public void setId(int id) {
		this.id = id;
	}

	public int getSite() {
		return site;
	}

	public void setSite(int site) {
		this.site = site;
	}

	public int getSubCat() {
		return subcat;
	}

	public void setSubCat(int subcat) {
		this.subcat = subcat;
	}

	public User getModifiedUser() {
		return modifiedUser;
	}

	public void setModifiedUser(User modifiedUser) {
		this.modifiedUser = modifiedUser;
	}

	public String getModifiedDate() {
		return modifiedDate;
	}

	public void setModifiedDate(String modifiedDate) {
		this.modifiedDate = modifiedDate;
	}

    // Needed to override hashCode for overriding equals (java contract)
    //   Hash code normally returns the memory address of the object so we will return the subcat
    public int hashCode() {
        return subcat;
    }

    public boolean equals(Object o) {
        MedicationIndicationList list = (MedicationIndicationList)o;

        if (this.subcat != list.getSubCat()) {
            return false;
        }

        return true;
    }
}