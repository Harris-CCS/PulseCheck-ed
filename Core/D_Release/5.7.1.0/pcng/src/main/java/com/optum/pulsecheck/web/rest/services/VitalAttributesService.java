package com.optum.pulsecheck.web.rest.services;

import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.VitalAttributeDAO;
import com.optum.pulsecheck.dao.VitalSignDAO;
import com.optum.pulsecheck.model.*;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 2/19/15.
 */

@Path("vitalattributes")
public class VitalAttributesService {

    @GET
    @Path("/")
    @Produces(MediaType.APPLICATION_JSON)
    // Return all vital sign headers and attached attributes for html rendering
    public static Response getVitalSignInfo(@Context HttpServletRequest servletRequest,
                                            @DefaultValue("false") @QueryParam("activeOnly") String activeOnly) {
        try {
            boolean activeOnlyFilter = Boolean.parseBoolean(activeOnly);

            Session session = (Session)servletRequest.getAttribute("session");
            Site site = session.getSite();
            List<VitalSign> vitalSigns = VitalSignDAO.getAllForSite(site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.VITAL_SIGNS), activeOnlyFilter);

            VitalSign[] vitalSignArray = new VitalSign[vitalSigns.size()];

            return Response.ok(vitalSigns.toArray(vitalSignArray)).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

    @GET
    @Path("{id}")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getVitalAttributesById(@Context HttpServletRequest servletRequest,
                                                   @PathParam("id") int id) {

        try {
            VitalSign vitalSign = VitalSignDAO.getById(id);

            return Response.ok(vitalSign).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }


    @PUT
    @Path("attributes/{id}")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public static Response updateAttributeForVitalSign(@Context HttpServletRequest servletRequest,
                                                       @PathParam("id") int id,
                                                       VitalAttribute vitalAttribute) {
        try {
            Session session = (Session)servletRequest.getAttribute("session");
            User user = session.getUser();

            if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W")) {
                return Response.serverError().build();
            }

            vitalAttribute = VitalAttributeDAO.updateAttribute(vitalAttribute);

            return Response.ok(vitalAttribute).build();
        }
        catch (DAOException e) {
            return Response.serverError().build();
        }
    }

    @POST
    @Path("attributes")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public static Response createAttributeForVitalSign(@Context HttpServletRequest servletRequest,
                                                       VitalAttribute vitalAttribute) {
        try {
            Session session = (Session)servletRequest.getAttribute("session");
            User user = session.getUser();

            if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W")) {
                return Response.serverError().build();
            }

            vitalAttribute = VitalAttributeDAO.createAttribute(vitalAttribute);

            return Response.ok(vitalAttribute).build();
        }
        catch (DAOException e) {
            return Response.serverError().build();
        }
    }


    @PUT
    @Path("{id}")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public static Response updateMultipleAttributesForVitalSign(@Context HttpServletRequest servletRequest,
                                                                @PathParam("id") int id,
                                                                VitalSign vitalSign) {

        try {
            Session session = (Session)servletRequest.getAttribute("session");
            User user = session.getUser();

            if (!user.getPermissions().getPermission(UserPermissions.CODES).equalsIgnoreCase("W")) {
                return Response.serverError().build();
            }

            List<VitalAttribute> updatedAttributes = new ArrayList<>();

            for (VitalAttribute attribute : vitalSign.getAttributes()) {
                updatedAttributes.add(VitalAttributeDAO.updateAttribute(attribute));
            }

            vitalSign.setAttributes(updatedAttributes);


            return Response.ok(vitalSign).build();
        }
        catch (DAOException e) {
            return Response.serverError().build();
        }
    }

}
