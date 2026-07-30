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

import com.optum.pulsecheck.dao.ClinicalPathwayDAO;
import com.optum.pulsecheck.model.ClinicalPathway;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;



@Path("clinicalpathways")
public class ClinicalPathwayService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<SearchResult> getClinicalPathways(
			@Context HttpServletRequest servletRequest,
			@QueryParam("name") String name,
			@QueryParam("resultLimit") int resultLimit) {

		Session session = (Session) servletRequest.getAttribute("session");
		List<SearchResult> results = new ArrayList<>();
		List<ClinicalPathway> clinicalPathways = ClinicalPathwayDAO.findClinicalPathwayByName(session.getSite(), name, resultLimit);
		for (ClinicalPathway clinicalPathway : clinicalPathways) {
			results.add(new SearchResult(Integer.toString(clinicalPathway.getId()), clinicalPathway.getName(), ""));
		}
		return results;
	}

}
