package com.optum.pulsecheck.web.rest.services;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.MultivaluedMap;
import javax.ws.rs.core.UriInfo;

import com.optum.pulsecheck.dao.ServicesDAO;
import com.optum.pulsecheck.model.Service;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

import java.util.ArrayList;

@Path("allservices")
public class ServicesService {
	
	@GET
	@Path("/orderentry")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getServicesOrderEntry(@Context HttpServletRequest servletRequest,
														 @Context UriInfo info) {
		Session session = (Session) servletRequest.getAttribute("session");
		MultivaluedMap<String, String> search = info.getQueryParameters();
		ArrayList<Service> services = null;
		String type = null;
		if (search.containsKey("name")) {
			type = ServicesDAO.NAME_TYPE;
			search.remove("name");
			services = ServicesDAO.findServicesByName(session.getSite(), search);
		} else if (search.containsKey("code")) {
			type = ServicesDAO.CODE_TYPE;
			search.remove("code");
			services = ServicesDAO.findServicesByCode(session.getSite(), search);
		}
		ArrayList<SearchResult> results= new ArrayList<>();
		for (Service service : services) {
			String val = type.equals(ServicesDAO.NAME_TYPE) ? service.getName() : service.getCode().trim();
			SearchResult result = new SearchResult(String.valueOf(service.getId()),
												   val,
												   "");
			results.add(result);
		}
		return results;
	}

	@GET
	@Path("/coding")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<Service> getServicesCoding(@Context HttpServletRequest servletRequest,
												@Context UriInfo info) {
		Session session = (Session) servletRequest.getAttribute("session");
		MultivaluedMap<String, String> search = info.getQueryParameters();
		return ServicesDAO.findServicesByNameOrCode(session.getSite(), search);
	}

}
