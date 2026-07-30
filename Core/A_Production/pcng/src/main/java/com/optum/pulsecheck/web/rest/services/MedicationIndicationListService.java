package com.optum.pulsecheck.web.rest.services;

import java.util.List;
import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.Consumes;
import javax.ws.rs.GET;
import javax.ws.rs.POST;
import javax.ws.rs.PUT;
import javax.ws.rs.DELETE;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;
import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.MedicationIndicationListDAO;
import com.optum.pulsecheck.model.MedicationIndicationList;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare.CodeShares;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;


@Path("medicationindicationlist")
public class MedicationIndicationListService {

	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public MedicationIndicationList getMedicationIndicationListById(
			@Context HttpServletRequest servletRequest,
			@PathParam("id") int id) {
		return MedicationIndicationListDAO.getMedIndicationListById(id);
	}

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<MedicationIndicationList> getMedicationIndicationList(
			@Context HttpServletRequest servletRequest) {
		Session session = (Session) servletRequest.getAttribute("session");
		List<MedicationIndicationList> medIndicationsList = MedicationIndicationListDAO.getMedIndicationList(getSiteId(session));
		return medIndicationsList;
	}

    @DELETE
    @Path("/{id}")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public Response deleteMedicationIndicationList(
	         @Context HttpServletRequest servletRequest,
	         @PathParam("id") int id) {
	    Session session = (Session) servletRequest.getAttribute("session");
        try {
            MedicationIndicationList medIndicationList = MedicationIndicationListDAO.getMedIndicationListById(id);

            MedicationIndicationListDAO.deleteMedIndicationList(medIndicationList);
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.ok(e.getMessage()).build();
        }
        return Response.ok(id).build();
    }

	@POST
	@Path("/")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public Response createMedicationIndicationList(
			@Context HttpServletRequest servletRequest,
			int subCat) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		int siteId = site.getId();
		User user = session.getUser();
		if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
			return Response.notModified("no permission").build();
		}
        MedicationIndicationList medIndicationList = new MedicationIndicationList();
        medIndicationList.setSubCat(subCat);
		medIndicationList.setSite(siteId);
		medIndicationList.setModifiedUser(user);

		try {
			MedicationIndicationListDAO.createMedIndicationList(medIndicationList);
		}
		catch (DAOException e) {
			e.printStackTrace();
			return Response.ok(e.getMessage()).build();
		}
		return Response.ok(MedicationIndicationListDAO.getMedIndicationListById(medIndicationList.getId())).build();
	}

    @PUT
    @Path("{subCat}")
    @Produces(MediaType.APPLICATION_JSON)
    public Response updateMedicationIndicationList(
            @Context HttpServletRequest servletRequest,
            @PathParam("subCat") int subCat){
        Session session = (Session) servletRequest.getAttribute("session");
        Site site = session.getSite();
        int siteId = site.getId();
        User user = session.getUser();
        if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W") || !session.isAdmin()) {
            return Response.notModified("no permission").build();
        }
        MedicationIndicationList medIndicationsList = new MedicationIndicationList();
        medIndicationsList.setSubCat(subCat);
        medIndicationsList.setSite(siteId);
        medIndicationsList.setModifiedUser(user);

        try {
            MedicationIndicationListDAO.updateMedicationIndicationList(medIndicationsList, siteId);
        }
        catch (DAOException e) {
            e.printStackTrace();
            return Response.ok(e.getMessage()).build();
        }
        return Response.ok(medIndicationsList).build();
    }

	private int getSiteId(Session session) {
		Site site = session.getSite();
		if (session.isAdmin()) {
			return site.getId();
		}
		return site.getCodeShare().getCodeShareSiteId(CodeShares.MED_INDICATION);
	}
}