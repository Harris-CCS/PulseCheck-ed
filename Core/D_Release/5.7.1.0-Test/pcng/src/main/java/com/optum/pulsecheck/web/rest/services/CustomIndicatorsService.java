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
import com.optum.pulsecheck.dao.CustomIndicatorsDAO;
import com.optum.pulsecheck.model.CustomIndicators;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

@Path("customindicators")
public class CustomIndicatorsService {

	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public CustomIndicators getCustomIndicatorsById(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") CustomIndicators.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("id") int id) {
		Session session = (Session) servletRequest.getAttribute("session");
		return CustomIndicatorsDAO.getCustomIndicatorsById(id, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}
	
	@GET
	@Path("/code/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public CustomIndicators getCustomIndicatorsByCode(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") CustomIndicators.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("code") String code) {
		Session session = (Session) servletRequest.getAttribute("session");
		return CustomIndicatorsDAO.getCustomIndicatorsByCode(code, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<CustomIndicators> getCustomIndicators(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") CustomIndicators.History history,
			@QueryParam("inactives") String inactives) {
		Session session = (Session) servletRequest.getAttribute("session");
		List<CustomIndicators> customIndicators = CustomIndicatorsDAO.getCustomIndicators(getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
		return customIndicators;
	}
	
	@PUT
	@Path("/{id}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response updateCustomIndicators(
			@Context HttpServletRequest servletRequest,
			@PathParam("id") int id,
			CustomIndicators customIndicators) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		int siteId = site.getId();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.serverError().build();
		}
		customIndicators.setId(id);
		customIndicators.setModifiedUser(user);
		try {
			CustomIndicatorsDAO.updateCustomIndicators(customIndicators);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}
		return Response.ok(CustomIndicatorsDAO.getCustomIndicatorsById(customIndicators.getId(), siteId, CustomIndicators.History.SUMMARY, true)).build();
	}
	
	@POST
	@Path("/")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response createCustomIndicators(
			@Context HttpServletRequest servletRequest,
			CustomIndicators customIndicators) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.notModified("no permission").build();
		}
		customIndicators.setSite(siteId);
		customIndicators.setModifiedUser(user);
		try {
			CustomIndicatorsDAO.createCustomIndicators(customIndicators);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(CustomIndicatorsDAO.getCustomIndicatorsById(customIndicators.getId(), siteId, CustomIndicators.History.SUMMARY, true)).build();
	}
	
	private int getSiteId(Session session) {
		Site site = session.getSite();
		if (session.isAdmin()) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(CodeShares.CUSTOM_INDICATORS);
	}
	
	private CustomIndicators.History getHistoryLookup(Session session, CustomIndicators.History history) {
		if (history != null) {
			return history;
		}
		if (session.isAdmin()) {
			return CustomIndicators.History.SUMMARY;
		}
		return CustomIndicators.History.NONE;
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
