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
import com.optum.pulsecheck.model.BarcodeDrug;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;

@Path("drugs/bc_name")
public class BarcodeNameService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<BarcodeDrug> getDrugs(
			@Context HttpServletRequest servletRequest, 
            @QueryParam("name") String name,
            @QueryParam("resultLimit") int limit) {

		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();

		List<BarcodeDrug> results = DrugDAO.findBarcodeDrugsByName(site, name, limit);
		return results;
	}
}