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

import com.optum.pulsecheck.dao.DrugDAO;
import com.optum.pulsecheck.dao.DrugPickListDAO;
import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

@Path("drugs/picklist")
public class DrugPickListService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getDrugs(@Context HttpServletRequest servletRequest,
	                                        @QueryParam("pickListType") String type,
	                                        @QueryParam("name") String name,
	                                        @QueryParam("resultLimit") int resultLimit) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		ArrayList<SearchResult> results= new ArrayList<>();
		if (resultLimit < 1) {
			resultLimit = DrugDAO.LIMIT;	
		}
		List<Drug> drugs = DrugPickListDAO.findDrugsByName(site, type, name, resultLimit);
		int count = 0;
		for (Drug drug : drugs) {
			if (count++ == resultLimit) {
				break;
			}
			String key = drug.getName();
			String value = drug.getName();
			String meta = "";
			SearchResult result = new SearchResult(key,
			                                       value,
			                                       meta);
			results.add(result);
			if (drug.getAltName().length() > 0 && count < resultLimit) {
				key = drug.getAltName();
				value = drug.getAltName();
				result = new SearchResult(key,
				                          value,
				                          meta);
				results.add(result);
				count++;
			}
		}
		return results;
	}
	
}