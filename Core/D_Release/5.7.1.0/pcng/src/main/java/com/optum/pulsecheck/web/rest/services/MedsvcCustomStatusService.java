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
import com.optum.pulsecheck.dao.MedsvcCustomStatusDAO;
import com.optum.pulsecheck.model.MedsvcCustomStatus;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

@Path("medsvccustomstatus")
public class MedsvcCustomStatusService {

	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public MedsvcCustomStatus getCustomStatusById(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") MedsvcCustomStatus.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("id") int id) {
		Session session = (Session) servletRequest.getAttribute("session");
		return MedsvcCustomStatusDAO.getCustomStatusById(id, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}
	
	@GET
	@Path("/code/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public MedsvcCustomStatus getCustomStatusByCode(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") MedsvcCustomStatus.History history,
			@QueryParam("inactives") String inactives,
			@PathParam("code") String code) {
		Session session = (Session) servletRequest.getAttribute("session");
		return MedsvcCustomStatusDAO.getCustomStatusByCode(code, getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
	}

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<MedsvcCustomStatus> getCustomStatuses(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") MedsvcCustomStatus.History history,
			@QueryParam("inactives") String inactives) {
		Session session = (Session) servletRequest.getAttribute("session");
		List<MedsvcCustomStatus> customStatuses = MedsvcCustomStatusDAO.getCustomStatuses(getSiteId(session), getHistoryLookup(session, history), includeInactives(session, inactives));
		return customStatuses;
	}
	
	@PUT
	@Path("/{id}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response updateCustomStatus(
			@Context HttpServletRequest servletRequest,
			@PathParam("id") int id,
			MedsvcCustomStatus customStatus) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		int siteId = site.getId();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.serverError().build();
		}
		customStatus.setId(id);
		customStatus.setModifiedUser(user);
		try {
			MedsvcCustomStatusDAO.updateCustomStatus(customStatus);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}
		return Response.ok(MedsvcCustomStatusDAO.getCustomStatusById(customStatus.getId(), siteId, MedsvcCustomStatus.History.SUMMARY, true)).build();
	}
	
	@POST
	@Path("/")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response createCustomStatus(
			@Context HttpServletRequest servletRequest,
			MedsvcCustomStatus customStatus) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.notModified("no permission").build();
		}
		customStatus.setSite(siteId);
		customStatus.setModifiedUser(user);
		try {
			MedsvcCustomStatusDAO.createCustomStatus(customStatus);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(MedsvcCustomStatusDAO.getCustomStatusById(customStatus.getId(), siteId, MedsvcCustomStatus.History.SUMMARY, true)).build();
	}
	
	private int getSiteId(Session session) {
		Site site = session.getSite();
		if (session.isAdmin()) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(CodeShares.MEDSVC_CUSTOM_STATUS);
	}
	
	private MedsvcCustomStatus.History getHistoryLookup(Session session, MedsvcCustomStatus.History history) {
		if (history != null) {
			return history;
		}
		if (session.isAdmin()) {
			return MedsvcCustomStatus.History.SUMMARY;
		}
		return MedsvcCustomStatus.History.NONE;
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
