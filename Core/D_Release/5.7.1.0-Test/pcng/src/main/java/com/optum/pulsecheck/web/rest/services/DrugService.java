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
import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

@Path("drugs")
public class DrugService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<SearchResult> getDrugs(@Context HttpServletRequest servletRequest, 
	                                   @QueryParam("name") String name,
	                                   @QueryParam("resultLimit") int resultLimit,
	                                   @QueryParam("simple") boolean simple,
	                                   @QueryParam("restricted") boolean restricted,
	                                   @QueryParam("erx_search") boolean erxSearch) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		List<SearchResult> results= new ArrayList<>();
		if (resultLimit < 1) {
			resultLimit = DrugDAO.LIMIT;	
		}
		
		List<Drug> drugs;
		if (restricted) {
			drugs = DrugDAO.findRestricedDrugsByName(site, name, resultLimit);
		}
		else if (simple) {
			drugs = DrugDAO.findDrugsBySimpleName(site, name, resultLimit);
		}
		else {
			drugs = DrugDAO.findDrugsByName(site, name, resultLimit, erxSearch);
		}		
		
		for (Drug drug : drugs) {
			results.add(new SearchResult(drug.getName(), drug.getName(), ""));
		}
		return results;
	}
}