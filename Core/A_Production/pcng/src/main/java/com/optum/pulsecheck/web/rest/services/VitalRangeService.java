package com.optum.pulsecheck.web.rest.services;

import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.VitalRangeAdminDAO;
import com.optum.pulsecheck.dao.VitalRangeDAO;
import com.optum.pulsecheck.dao.VitalTypeDAO;
import com.optum.pulsecheck.model.*;
import com.optum.pulsecheck.model.collections.VitalRangeCollection;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.Response;
import javax.ws.rs.core.MediaType;
import java.util.List;

/**
 * Created by zsyed1 on 3/20/15.
 */

@Path("vitalrange")
public class VitalRangeService {

    @GET
    @Path("/")
    @Produces(MediaType.APPLICATION_JSON)
    // Return all vital sign headers and attached attributes for html rendering
    public static Response getVitalSignInfo(@Context HttpServletRequest servletRequest) {
        try {

            Session session = (Session)servletRequest.getAttribute("session");
            Site site = session.getSite();

            List<VitalRange> vitalRanges = VitalRangeDAO.getAllForSite(site.getId());
            VitalRange[] vitalRangeArray = new VitalRange[vitalRanges.size()];

            return Response.ok(vitalRanges.toArray(vitalRangeArray)).build();

        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

    @GET
    @Path("types")
    @Produces(MediaType.APPLICATION_JSON)
    // Return the order of the vital sign types
    public static Response getVitalTypes(@Context HttpServletRequest servletRequest) {
        try {
            List<VitalType> vitalTypes = VitalTypeDAO.getVitalTypes();

            VitalType[] vitalTypesArray = new VitalType[vitalTypes.size()];

            return Response.ok(vitalTypes.toArray(vitalTypesArray)).build();
        }
        catch (DAOException e) {
            return Response.serverError().build();
        }
    }

    @GET
    @Path("history/all")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getChangeHistory(@Context HttpServletRequest servletRequest) {
        try {
            Session session = (Session)servletRequest.getAttribute("session");
            Site site = session.getSite();
            User user = session.getUser();

            if (user.getPermissions().getPermission(UserPermissions.RECORD_CHANGES).equalsIgnoreCase("X")) {
                return Response.serverError().build();
            }

            List<VitalRangeAdmin> changeHistory = VitalRangeAdminDAO.getChangeHistoryForSite(site.getId());
            VitalRangeAdmin[] changeHistoryArray = new VitalRangeAdmin[changeHistory.size()];

            return Response.ok(changeHistory.toArray(changeHistoryArray)).build();

        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

    @GET
    @Path("history")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getLatestChangeRecord(@Context HttpServletRequest servletRequest) {
        try {
            Session session = (Session)servletRequest.getAttribute("session");
            Site site = session.getSite();
            User user = session.getUser();

            // User must have read or higher access for record changes
            if (user.getPermissions().getPermission(UserPermissions.RECORD_CHANGES).equalsIgnoreCase("X")) {
                return Response.serverError().build();
            }

            VitalRangeAdmin changeHistory = VitalRangeAdminDAO.getLatestChangeRecordForSite(site.getId());

            return Response.ok(changeHistory).build();

        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

    @PUT
    @Path("/")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    // Update all the range values submitted
    public static Response updateVitalRanges(@Context HttpServletRequest servletRequest,
                                             VitalRangeCollection vitalRangeCollection) {
        try {

            Session session = (Session)servletRequest.getAttribute("session");
            Site site = session.getSite();
            User user = session.getUser();

            if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W")) {
                return Response.serverError().build();
            }


            List<VitalRange> vitalRanges = vitalRangeCollection.getVitalRanges();

            StringBuilder auditHistory = new StringBuilder();

            for(int i=0; i<vitalRanges.size(); i++) {
                VitalRange vitalRange = vitalRanges.get(i);

                // Make sure we are only updating the current site ranges
                vitalRange.setSite(site.getId());
                VitalRangeDAO.updateRange(vitalRange);

                auditHistory.append(vitalRange.getAgeStart())
                            .append("-")
                            .append(vitalRange.getAgeEnd())
                            .append(" days: (")
                            .append(vitalRange.getType().getName())
                            .append(" / ")
                            .append(vitalRange.getRangeType().getName())
                            .append(") = ")
                            .append(vitalRange.getValue())
                            .append("\n");
            }

            VitalRangeAdminDAO.createChangeRecord(user, site.getId(), auditHistory.toString());

            return Response.ok(vitalRanges.size()).build();

        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

}
