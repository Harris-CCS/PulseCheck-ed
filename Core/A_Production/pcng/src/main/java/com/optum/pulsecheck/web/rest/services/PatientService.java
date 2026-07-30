package com.optum.pulsecheck.web.rest.services;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.PathParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.UriInfo;

import com.optum.pulsecheck.dao.PatientDAO;
import com.optum.pulsecheck.model.Patient;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.User;

import java.util.List;

@Path("patients")
public class PatientService {

	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public Patient getPatientById(
			@Context HttpServletRequest servletRequest,
			@PathParam("id") String id) {

		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		int siteId = user.getSiteId();

		return PatientDAO.getPatientById(siteId, id);
	}
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<Patient> getPatients(
			@Context HttpServletRequest servletRequest,
			@Context UriInfo info) {

		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		int siteId = user.getSiteId();

		return PatientDAO.getPatients(siteId, info.getQueryParameters());
	}
	
}
