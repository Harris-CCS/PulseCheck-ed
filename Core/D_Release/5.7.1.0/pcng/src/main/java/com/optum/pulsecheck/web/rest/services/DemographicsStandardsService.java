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
import com.optum.pulsecheck.dao.DemographicsStandardsDAO;
import com.optum.pulsecheck.model.DemographicsStandards;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

@Path("demographicsstandards")
public class DemographicsStandardsService {

	@GET
	@Path("/{type}")
	@Produces(MediaType.APPLICATION_JSON)
	public List<DemographicsStandards> getDemographicsStandardsByType(
			@Context HttpServletRequest servletRequest,
			@PathParam("type") String type) {
		Session session = (Session) servletRequest.getAttribute("session");
		try {		
			List<DemographicsStandards> demographics = DemographicsStandardsDAO.getDemographicsStandardsByType(type, getSiteId(session));
			return demographics;
        } catch (DAOException e) {
            e.printStackTrace();
        }
		return null;
	}
	
	@GET
	@Path("/{type}/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public DemographicsStandards getDemographicsStandardsByCode(
			@Context HttpServletRequest servletRequest,
			@PathParam("code") String code,
			@PathParam("type") String type) {
		Session session = (Session) servletRequest.getAttribute("session");
		try {		
			DemographicsStandards demographics = DemographicsStandardsDAO.getDemographicsStandardsByCode(type, code, getSiteId(session));
			return demographics;
        } catch (DAOException e) {
            e.printStackTrace();
        }
		return null;
	}
	
	@PUT
	@Path("/{type}/{code}")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response updateDemographicsStandards(
			@Context HttpServletRequest servletRequest,
			@PathParam("type") String type,
			DemographicsStandards demographics) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		int siteId = site.getId();
		DemographicsStandards demos = null;
//		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
//			return Response.serverError().build();
//		}
		try {
			DemographicsStandardsDAO.updateDemographicsStandards(demographics);
			demos = DemographicsStandardsDAO.getDemographicsStandardsByCode(demographics.getType(), demographics.getCode(), siteId);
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
	public Response createDemographicsStandards(
			@Context HttpServletRequest servletRequest,
			DemographicsStandards demographics) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		DemographicsStandards demos = null;
//		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
//			return Response.notModified("no permission").build();
//		}
		try {
			DemographicsStandardsDAO.createDemographicsStandards(demographics);
			demos = DemographicsStandardsDAO.getDemographicsStandardsByCode(demographics.getType(), demographics.getCode(), siteId);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(demos).build();
	}
	
	private int getSiteId(Session session) {
		Site site = session.getSite();
		if (session.isAdmin()) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(CodeShares.RACE);
	}

}
