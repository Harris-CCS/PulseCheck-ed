package com.optum.pulsecheck.web.rest.services;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;

import com.optum.pulsecheck.dao.ComplaintDAO;
import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.model.*;
import com.optum.pulsecheck.web.rest.presentation.SearchResult;

import java.sql.Date;
import java.sql.Timestamp;
import java.text.DateFormat;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

@Path("complaints")
public class ComplaintService {
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public ArrayList<SearchResult> getComplaints(@Context HttpServletRequest servletRequest,
			@QueryParam("name") String name,
			@QueryParam("returnIcd") boolean returnIcd,
			@QueryParam("resultLimit") int resultLimit) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();



        ArrayList<SearchResult> results= new ArrayList<>();
		List<Complaint> complaints = ComplaintDAO.findComplaintsByName(site, name, resultLimit);
		for (Complaint complaint : complaints) {
			String key;
			String value = complaint.getName();
			String meta = Complaint.STATUS_HIGH_RISK.equals(complaint.getStatus())
					? "High risk"
					: "";
			if (returnIcd) {
				String icdCode = "";
				if (!site.getOptions().getOption(SiteOptions.CHIEF_CMPL_FINAL_DX).equals(SiteOptionValue.NONE)) {
					if (site.getOptions().getOption(SiteOptions.ICD_REVISION).equals(SiteOptionValue.ICD9)) {

                        icdCode = complaint.getCodeByCodeSystem(CodeSystem.ICD9);

					}
					else if (site.getOptions().getOption(SiteOptions.ICD_REVISION).equals(SiteOptionValue.ICD10) ||
							 site.getOptions().getOption(SiteOptions.ICD_REVISION).equals(SiteOptionValue.ICD10_TRANSITION)) {

                        icdCode = complaint.getCodeByCodeSystem(CodeSystem.ICD10);

					}
				}
				key = complaint.getName() + "|" + icdCode + "|" + complaint.getStatus();
			}
			else {
				key = complaint.getStatus();
			}
			SearchResult result = new SearchResult(key,
					                               value,
					                               meta);
			results.add(result);
		}
		return results;
	}

    @GET
    @Path("{id}")
    @Produces(MediaType.APPLICATION_JSON)
    public Response getComplaintById(@Context HttpServletRequest servletRequest,
                                      @PathParam("id") int id) {
        try {
            Session session = (Session) servletRequest.getAttribute("session");
            User user = session.getUser();

            if (user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("X")) {
                return Response.serverError().build();
            }



            Complaint complaint = ComplaintDAO.findComplaintById(id);
            if (complaint != null) {
                return Response.ok(complaint).build();
            } else {
                return Response.serverError().build();
            }
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }


    @PUT
    @Path("{id}")
    @Produces(MediaType.APPLICATION_JSON)
    public Response updateComplaint(@Context HttpServletRequest servletRequest, Complaint complaint) {
        try {
            Session session = (Session) servletRequest.getAttribute("session");
            User user = session.getUser();

            if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W")) {
                return Response.serverError().build();
            }

            complaint.setUserChange(user.getId());
            complaint.setSite(session.getSite().getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.COMPLAINT));

            complaint = ComplaintDAO.updateComplaint(complaint);

            return Response.ok(complaint).build();
        } catch (DAOException e ){
            return Response.serverError().build();
        }
    }


    @POST
    @Path("/")
    @Produces(MediaType.APPLICATION_JSON)
    public Response createNewComplaint(@Context HttpServletRequest servletRequest, Complaint complaint) {
        try {
            Session session = (Session) servletRequest.getAttribute("session");
            User user = session.getUser();

            if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W")) {
                return Response.serverError().build();
            }

            complaint.setUserAdd(user.getId());
            complaint.setSite(session.getSite().getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.COMPLAINT));

            complaint = ComplaintDAO.createComplaint(complaint);

            return Response.ok(complaint).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }
}
