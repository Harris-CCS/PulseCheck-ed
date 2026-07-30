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
import com.optum.pulsecheck.dao.DurationOverrideDAO;
import com.optum.pulsecheck.model.DurationOverride;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

@Path("durationoverride")
public class DurationOverrideService {

	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public DurationOverride getDurationOverrideById(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") DurationOverride.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("id") int id) {
		Session session = (Session) servletRequest.getAttribute("session");
		return DurationOverrideDAO.getDurOverrideById(id, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}
	
	@GET
	@Path("/code/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public DurationOverride getDurationOverrideByCode(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") DurationOverride.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("code") String code) {
		Session session = (Session) servletRequest.getAttribute("session");
		return DurationOverrideDAO.getDurOverrideByCode(code, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<DurationOverride> getDurationOverride(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") DurationOverride.History history,
			@QueryParam("inactives") String inactives) {
		Session session = (Session) servletRequest.getAttribute("session");
		List<DurationOverride> durOverrides = DurationOverrideDAO.getDurOverride(getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
		return durOverrides;
	}
	
	@PUT
	@Path("/{id}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response updateDurationOverride(
			@Context HttpServletRequest servletRequest,
			@PathParam("id") int id,
			DurationOverride durOverride) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		int siteId = site.getId();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.serverError().build();
		}
		durOverride.setId(id);
		durOverride.setModifiedUser(user);
		try {
			DurationOverrideDAO.updateDurOverride(durOverride);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}
		return Response.ok(DurationOverrideDAO.getDurOverrideById(durOverride.getId(), siteId, DurationOverride.History.SUMMARY, true)).build();
	}
	
	@POST
	@Path("/")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response createDurationOverride(
			@Context HttpServletRequest servletRequest,
			DurationOverride durOverride) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.notModified("no permission").build();
		}
		durOverride.setSite(siteId);
		durOverride.setModifiedUser(user);
		try {
			DurationOverrideDAO.createDurOverride(durOverride);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(DurationOverrideDAO.getDurOverrideById(durOverride.getId(), siteId, DurationOverride.History.SUMMARY, true)).build();
	}
	
	private int getSiteId(Session session) {
		Site site = session.getSite();
		if (session.isAdmin()) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(CodeShares.DUR_OVERRIDE);
	}
	
	private DurationOverride.History getHistoryLookup(Session session, DurationOverride.History history) {
		if (history != null) {
			return history;
		}
		if (session.isAdmin()) {
			return DurationOverride.History.SUMMARY;
		}
		return DurationOverride.History.NONE;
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
