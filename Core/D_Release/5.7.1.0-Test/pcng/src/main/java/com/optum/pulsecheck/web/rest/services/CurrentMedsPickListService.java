package com.optum.pulsecheck.web.rest.services;

import java.util.ArrayList;
import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.CurrentMedsPickListDAO;
import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

@Path("drugs/picklist/currentmeds")
public class CurrentMedsPickListService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getDrugs(@Context HttpServletRequest servletRequest, 
			                                @QueryParam("name") String name) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		ArrayList<SearchResult> results= new ArrayList<>();
		List<Drug> drugs = CurrentMedsPickListDAO.findDrugsByName(site, name);
		for (Drug drug : drugs) {
			String key = drug.getName();
			String value = drug.getName();
			String meta = "";
			SearchResult result = new SearchResult(key,
					                               value,
					                               meta);
			results.add(result);
			if(drug.getAltName().length() > 0) {
				key = drug.getAltName();
				value = drug.getAltName();
				meta = "";
				result = new SearchResult(key,
						                  value,
						                  meta);
				results.add(result);
			}
		}
		return results;
	}
	
}