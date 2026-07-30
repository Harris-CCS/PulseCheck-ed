package com.optum.pulsecheck.web.rest.services;

import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.FlowsheetAssessmentDAO;
import com.optum.pulsecheck.model.*;
import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;

import java.util.List;

@Path("flowsheet")
public class FlowsheetService {

	@GET
	@Path("/assessments/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public FlowsheetAssessment getAssessmentById(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") FlowsheetAssessment.History history,
			@PathParam("id") int id) {
		Session session = (Session) servletRequest.getAttribute("session");
		return FlowsheetAssessmentDAO.getFlowsheetAssessmentById(id, session.getSite().getId(), getHistoryLookup(session, history));
	}

	@GET
	@Path("/assessments/name/{name}")
	@Produces(MediaType.APPLICATION_JSON)
	public FlowsheetAssessment getAssessmentByName(
			@Context HttpServletRequest servletRequest,
			@QueryParam("history") FlowsheetAssessment.History history,
			@PathParam("name") String name) {
		Session session = (Session) servletRequest.getAttribute("session");
		return FlowsheetAssessmentDAO.getFlowsheetAssessmentByName(name, session.getSite().getId(), getHistoryLookup(session, history));
	}

    @GET
    @Path("/assessments")
    @Produces(MediaType.APPLICATION_JSON)
    public List<FlowsheetAssessment> getAssessments(
    		@Context HttpServletRequest servletRequest,
    		@QueryParam("history") FlowsheetAssessment.History history){
        Session session = (Session) servletRequest.getAttribute("session");
        return FlowsheetAssessmentDAO.getFlowsheetAssessments(session.getSite().getId(), getHistoryLookup(session, history));
    }


    @PUT
    @Path("/assessments/{id}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response updateAssessment(
    		@Context HttpServletRequest servletRequest,
    		@PathParam("id") int id,
    		FlowsheetAssessment assessment) {
        Session session = (Session) servletRequest.getAttribute("session");
        User user = session.getUser();
        Site site = session.getSite();
        int siteId = site.getId();

        if (!user.getPermissions().getPermission(UserPermissions.ADMINISTRATORS).equalsIgnoreCase("W") || !session.isAdmin()) {
            return Response.notModified("no permission").build();
        }

        assessment.setId(id);
        assessment.setModifiedUser(user);
        try {
        	FlowsheetAssessmentDAO.updateFlowsheetAssessment(assessment);
        }
        catch (DAOException e) {
        	e.printStackTrace();
            return Response.ok(e.getMessage()).build();
        }
        return Response.ok(FlowsheetAssessmentDAO.getFlowsheetAssessmentById(assessment.getId(), siteId, FlowsheetAssessment.History.SUMMARY)).build();
    }

    @POST
    @Path("/assessments")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response createAssessment(
    		@Context HttpServletRequest servletRequest,
    		FlowsheetAssessment assessment) {
        Session session = (Session) servletRequest.getAttribute("session");
        User user = session.getUser();
        Site site = session.getSite();
        int siteId = site.getId();

        if (!user.getPermissions().getPermission(UserPermissions.ADMINISTRATORS).equalsIgnoreCase("W") || !session.isAdmin()) {
            return Response.notModified("no permission").build();
        }

        assessment.setSite(siteId);
        assessment.setModifiedUser(user);
        try {
            FlowsheetAssessmentDAO.createFlowsheetAssessment(assessment);
        }
        catch (DAOException e) {
            e.printStackTrace();
            return Response.ok(e.getMessage()).build();
        }
        return Response.ok(FlowsheetAssessmentDAO.getFlowsheetAssessmentById(assessment.getId(), siteId, FlowsheetAssessment.History.SUMMARY)).build();
    }
    
    private FlowsheetAssessment.History getHistoryLookup(Session session, FlowsheetAssessment.History history) {
    	if (history != null) {
    		return history;
    	}
    	if (session.isAdmin()) {
    		return FlowsheetAssessment.History.SUMMARY;
    	}
    	return FlowsheetAssessment.History.NONE;
    }
}
