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
import javax.ws.rs.core.UriInfo;
import javax.ws.rs.core.MultivaluedMap;

import com.optum.pulsecheck.dao.DrugDAO;
import com.optum.pulsecheck.dao.DrugPickListDAO;
import com.optum.pulsecheck.dao.DrugAdminPickListDAO;
import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.DrugAdmin;
import com.optum.pulsecheck.model.DrugAdminCategory;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteOptions;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

@Path("drugs/admin/picklist")
public class DrugAdminPickListService {

	@GET
	@Path("/allergies")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getAllergies(@Context HttpServletRequest servletRequest,
	                                            @Context UriInfo info) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		MultivaluedMap<String, String> search = info.getQueryParameters();
		List<Drug> drugs = new ArrayList<>();
		String op = null;
		String name = null;
		int resultLimit = DrugDAO.LIMIT;
		if (search.containsKey("op")) {
			op = search.getFirst("op");
			search.remove("op");
		}
		if (search.containsKey("name")) {
			name = search.getFirst("name");
			search.remove("name");
		}
		if (search.containsKey("resultLimit")) {
			resultLimit = Integer.parseInt(search.getFirst("resultLimit"));
			search.remove("resultLimit");
		}
		ArrayList<SearchResult> results= new ArrayList<>();
		if (op.equals(DrugAdmin.OP_FIND)) {
			drugs = DrugPickListDAO.findDrugsByName(site, Drug.TYPE_ALLERGIES, name, resultLimit);
		}
		else {
			drugs = DrugDAO.findDrugsByName(site, name, resultLimit);
		}
		for (Drug drug : drugs) {
			String key = drug.getName();
			String value = drug.getName();
			String meta = "";
			SearchResult result = new SearchResult(key,
			                                       value,
			                                       meta);
			results.add(result);
		}
		return results;
	}

	@GET
	@Path("/allergies/cat")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getAllergyCats(@Context HttpServletRequest servletRequest,
	                                              @Context UriInfo info) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		MultivaluedMap<String, String> search = info.getQueryParameters();
		List<Drug> drugs = new ArrayList<>();
		String name = null;
		int resultLimit = DrugDAO.LIMIT;
		if (search.containsKey("name")) {
			name = search.getFirst("name");
			search.remove("name");
		}
		if (search.containsKey("resultLimit")) {
			resultLimit = Integer.parseInt(search.getFirst("resultLimit"));
			search.remove("resultLimit");
		}
		ArrayList<SearchResult> results= new ArrayList<>();
		String drugDB = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);
		List<DrugAdminCategory> drugCats = new ArrayList<>();
		drugCats = DrugAdminPickListDAO.findDrugsByCategory(name, drugDB, resultLimit);
		for (DrugAdminCategory drug : drugCats) {
			String key = drug.getName();
			String value = drug.getName();
			String meta = "";
			SearchResult result = new SearchResult(key,
			                                       value,
			                                       meta);
			results.add(result);
		}
		return results;
	}

	@GET
	@Path("/currMeds")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getCurrentMeds(@Context HttpServletRequest servletRequest,
	                                              @Context UriInfo info) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		MultivaluedMap<String, String> search = info.getQueryParameters();
		List<DrugAdmin> drugs = new ArrayList<>();
		int resultLimit = DrugDAO.LIMIT;
		if (search.containsKey("resultLimit")) {
			resultLimit = Integer.parseInt(search.getFirst("resultLimit"));
			search.remove("resultLimit");
		}
		ArrayList<SearchResult> results= new ArrayList<>();
		drugs = DrugAdminPickListDAO.findDrugsByNameOrNDC(site, resultLimit, search);
		for (DrugAdmin drug : drugs) {
			String key = drug.getName();
			String value = drug.getName();
			String meta = drug.getNdc();
			SearchResult result = new SearchResult(key,
			                                       value,
			                                       meta);
			results.add(result);
		}
		return results;
	}

}