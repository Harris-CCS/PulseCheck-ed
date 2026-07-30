package com.optum.pulsecheck.web.rest.services;

import java.util.ArrayList;
import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.DefaultValue;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.FormularyDAO;
import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

@Path("drugs/formulary")
public class FormularyService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<SearchResult> getDrugs(
			@Context HttpServletRequest servletRequest, 
            @QueryParam("name") String name,
            @QueryParam("filter[]") List<String> filters,
            @DefaultValue("false") @QueryParam("exact") Boolean exact,
            @DefaultValue("false") @QueryParam("erx_search") Boolean erx_search) {

		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		List<SearchResult> results= new ArrayList<>();
		List<Drug> drugs = FormularyDAO.findDrugsByName(site, name, filters, exact, erx_search);
		for (Drug drug : drugs) {
			String key = drug.getName();
			String value = drug.getName();
			String meta = "";
			SearchResult result = new SearchResult(key, value, meta);
			results.add(result);
		}
		return results;
	}

	@GET
	@Path("/{type}")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getDrugsByType(@Context HttpServletRequest servletRequest, 
			                                      @PathParam("type") String type, 
			                                      @QueryParam("term") String term) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		ArrayList<SearchResult> results= new ArrayList<>();
		List<Drug> drugs = FormularyDAO.findDrugsByType(site, type, term);
		String key = null;
		String value = null;
		String meta = "";
		for (Drug drug : drugs) {
			if (type.equals(FormularyDAO.TYPE_NDC)) {
				key = drug.getNdc();
			} else if (type.equals(FormularyDAO.TYPE_SVC)) {
				key = drug.getSvc();
			} else if (type.equals(FormularyDAO.TYPE_ALIENCODE)) {
				key = drug.getHospitalId();
			}
			value = key;
			meta = drug.getName();
			SearchResult result = new SearchResult(key,
					                               value,
					                               meta);
			results.add(result);
		}
		return results;
	}
	
}