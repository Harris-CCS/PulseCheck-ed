package com.optum.pulsecheck.model;

import com.optum.pulsecheck.dao.SiteSettingsDAO;

import java.util.List;

public class SiteOptions {

	public static final int ICD_REVISION = 26;
	public static final int DRUG_DB_VENDOR = 54;
	public static final int CHIEF_CMPL_FINAL_DX = 107;
	public static final int LIMIT_ALLERGY_SEARCH = 52;

	private String options;
    private List<SiteSetting> settings;

  public SiteOptions() {

  }
  
	public SiteOptions(String options, List<SiteSetting> settings) {
		this.options = options;
        this.settings = settings;
	}
	
	public String getOption(int option) {
		return options.substring(option, (option + 1));
	}


    public String getSetting(String key) {
        for (SiteSetting setting : this.settings) {
            if (key.equalsIgnoreCase(setting.getKey())) {
                return setting.getValue();
            }
        }
        return null;
    }
}