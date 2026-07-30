package com.optum.pulsecheck.web.rest.services;

import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.DrugDAO;
import com.optum.pulsecheck.model.GroupedDrug;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;

@Path("drugs/group")
public class GroupedDrugService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<GroupedDrug> getDrugs(
			@Context HttpServletRequest servletRequest, 
            @QueryParam("name") String name,
            @QueryParam("resultLimit") int limit) {

		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();

		List<GroupedDrug> results = DrugDAO.findGroupedDrugsByName(site, name, limit);
		return results;
	}
}