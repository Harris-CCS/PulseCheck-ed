package com.optum.pulsecheck.web.rest.services;

import java.util.List;
import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.Consumes;
import javax.ws.rs.GET;
import javax.ws.rs.POST;
import javax.ws.rs.PUT;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;
import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.MedicationIndicationDAO;
import com.optum.pulsecheck.model.MedicationIndication;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

@Path("medicationindication")
public class MedicationIndicationService {

	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public MedicationIndication getMedicationIndicationById(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") MedicationIndication.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("id") int id) {
		Session session = (Session) servletRequest.getAttribute("session");
		return MedicationIndicationDAO.getMedIndicationById(id, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}
	
	@GET
	@Path("/code/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public MedicationIndication getMedicationIndicationByCode(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") MedicationIndication.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("code") String code) {
		Session session = (Session) servletRequest.getAttribute("session");
		return MedicationIndicationDAO.getMedIndicationByCode(code, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<MedicationIndication> getMedicationIndication(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") MedicationIndication.History history,
			@QueryParam("inactives") String inactives) {
		Session session = (Session) servletRequest.getAttribute("session");
		List<MedicationIndication> medIndications = MedicationIndicationDAO.getMedIndication(getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
		return medIndications;
	}
	
	@PUT
	@Path("/{id}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response updateMedicationIndication(
			@Context HttpServletRequest servletRequest,
			@PathParam("id") int id,
			MedicationIndication medIndication) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		int siteId = site.getId();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.serverError().build();
		}
		medIndication.setId(id);
		medIndication.setModifiedUser(user);
		try {
			MedicationIndicationDAO.updateMedIndication(medIndication);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}
		return Response.ok(MedicationIndicationDAO.getMedIndicationById(medIndication.getId(), siteId, MedicationIndication.History.SUMMARY, true)).build();
	}
	
	@POST
	@Path("/")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response createMedicationIndication(
			@Context HttpServletRequest servletRequest,
			MedicationIndication medIndication) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.notModified("no permission").build();
		}
		medIndication.setSite(siteId);
		medIndication.setModifiedUser(user);
		try {
			MedicationIndicationDAO.createMedIndication(medIndication);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(MedicationIndicationDAO.getMedIndicationById(medIndication.getId(), siteId, MedicationIndication.History.SUMMARY, true)).build();
	}
	
	private int getSiteId(Session session) {
		Site site = session.getSite();
		if (session.isAdmin()) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(CodeShares.MED_INDICATION);
	}
	
	private MedicationIndication.History getHistoryLookup(Session session, MedicationIndication.History history) {
		if (history != null) {
			return history;
		}
		if (session.isAdmin()) {
			return MedicationIndication.History.SUMMARY;
		}
		return MedicationIndication.History.NONE;
	}

	private boolean includeInactives(Session session, String inactives) {
		if (inactives != null) {
			return inactives.equalsIgnoreCase("true");
		}
		if (session.isAdmin()) {
			return true;
		}
		return false;
	}
}
