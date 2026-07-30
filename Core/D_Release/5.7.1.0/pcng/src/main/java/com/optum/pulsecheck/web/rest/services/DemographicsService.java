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
import com.optum.pulsecheck.dao.DemographicsDAO;
import com.optum.pulsecheck.model.Demographics;
import com.optum.pulsecheck.model.Race;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

@Path("demographics")
public class DemographicsService {

	@GET
	@Path("/{type}")
	@Produces(MediaType.APPLICATION_JSON)
	public List<Demographics> getDemographicsByType(
			@Context HttpServletRequest servletRequest,
			@PathParam("type") String type) {
		Session session = (Session) servletRequest.getAttribute("session");
		try {
			List<Demographics> demographics = DemographicsDAO.getDemographicsByType(type, getSiteId(session));
			return demographics;
        } catch (DAOException e) {
            e.printStackTrace();
        }
		return null;
	}

	@GET
	@Path("/{type}/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public Demographics getDemographicsByCode(
			@Context HttpServletRequest servletRequest,
			@PathParam("code") String code,
			@PathParam("type") String type) {
		Session session = (Session) servletRequest.getAttribute("session");
		try {
			Demographics demographics = DemographicsDAO.getDemographicsByCode(type, code, getSiteId(session));
			return demographics;
        } catch (DAOException e) {
            e.printStackTrace();
        }
		return null;
	}

	@GET
	@Path("/search/race/{text}")
	@Produces(MediaType.APPLICATION_JSON)
	public List<Race> searchRaceByText(
			@Context HttpServletRequest servletRequest,
			@PathParam("text") String text
	) {
		Session session = (Session) servletRequest.getAttribute("session");
		try {
			List<Race> races = DemographicsDAO.searchRaceByText(text, getSiteId(session, Demographics.RACE));
			return races;
        } catch (DAOException e) {
            e.printStackTrace();
        }
		return null;
	}

	@PUT
	@Path("/{type}/{code}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response updateDemographics(
			@Context HttpServletRequest servletRequest,
			@PathParam("type") String type,
			Demographics demographics) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		int siteId = site.getId();
		Demographics demos = null;
//		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
//			return Response.serverError().build();
//		}
		try {
			DemographicsDAO.updateDemographics(demographics);
			demos = DemographicsDAO.getDemographicsByCode(demographics.getType(), demographics.getCode(), siteId);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}

		return Response.ok(demos).build();
	}

	@POST
	@Path("/{type}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response createDemographics(
			@Context HttpServletRequest servletRequest,
			Demographics demographics) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		Demographics demos = null;
//		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
//			return Response.notModified("no permission").build();
//		}
		try {
			DemographicsDAO.createDemographics(demographics);
			demos = DemographicsDAO.getDemographicsByCode(demographics.getType(), demographics.getCode(), siteId);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(demos).build();
	}

    @GET
    @Path("/{type}/count")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getCountOfCodeSet(
	               @Context HttpServletRequest servletRequest,
	               @PathParam("type") String type) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
        try {
            int count = DemographicsDAO.getCountOfCodeSet(type, siteId);
            return Response.ok(count).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

	private int getSiteId(Session session) {
		Site site = session.getSite();
		return site.getId();
	}

	private int getSiteId(Session session, String type) {
		Site site = session.getSite();
//		if (session.isAdmin()) {
//			return site.getId();
//		}
		CodeShares codeShare = null;
		switch (type) {
			case Demographics.RACE: codeShare = CodeShares.RACE;
			break;
			case Demographics.ETHNICITY: codeShare = CodeShares.ETHNICITY;
			break;
			case Demographics.GENDER_IDENTITY: codeShare = CodeShares.GENDER_IDENTITY;
			break;
			case Demographics.SEXUAL_ORIENTATION: codeShare = CodeShares.SEXUAL_ORIENTATION;
			break;
			default:
			break;
		}
		if (codeShare == null) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(codeShare);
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
