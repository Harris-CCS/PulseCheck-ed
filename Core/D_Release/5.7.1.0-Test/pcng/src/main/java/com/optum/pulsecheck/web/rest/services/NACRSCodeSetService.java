package com.optum.pulsecheck.web.rest.services;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;

import com.optum.pulsecheck.dao.*;
import com.optum.pulsecheck.model.*;

import java.util.ArrayList;
import java.util.List;

/**
 * Created by jhoos on 6/7/17.
 */

@Path("nacrscodeset")
public class NACRSCodeSetService {

    @GET
    @Path("search")
    @Produces(MediaType.APPLICATION_JSON)
    public List<NACRSCodeSet> searchNACRSCodeSet(@Context HttpServletRequest servletRequest,
                                                       @QueryParam("code") String code,
                                                       @QueryParam("search-criteria-code") String codeFilter,
                                                       @QueryParam("description") String description,
                                                       @QueryParam("search-criteria-description") String descriptionFilter,
                                                       @DefaultValue("false") @QueryParam("cs_nacrs") String nacrs,
                                                       @DefaultValue("250")@QueryParam("resultLimit") int resultLimit) {

        if (code == null && description == null) {
            return new ArrayList<NACRSCodeSet>();
        }

        if (code != null) {
            if (codeFilter != null ) {
                switch(codeFilter) {
                    case "starting":
                        code = code + "%";
                        break;
                    case "ending":
                        code = "%" + code;
                        break;
                    case "anywhere":
                    default:
                        code = "%" + code + "%";
                        break;
                }
            }
            else {
                code = "%" + code + "%";
            }
        }

        if (description != null) {
            if (descriptionFilter != null ) {
                switch(descriptionFilter) {
                    case "starting":
                        description = description + "%";
                        break;
                    case "ending":
                        description = "%" + description;
                        break;
                    case "anywhere":
                    default:
                        description = "%" + description + "%";
                        break;
                }
            }
            else {
                description = "%" + description + "%";
            }
        }

        try {
            ResultsOptions resultsOptions = new ResultsOptions();
            resultsOptions.setLimit(resultLimit);

            return NACRSCodeSetDAO.searchByCodeOrName(code, description, resultsOptions);

        } catch (DAOException e) {
            e.printStackTrace();
        }
        return null;
    }


    @GET
    @Path("/{id}")
    @Produces(MediaType.APPLICATION_JSON)
    public Response getNACRSCodeSet(@PathParam("id") int id) {
        try {
            NACRSCodeSet codes = NACRSCodeSetDAO.getNACRSCodeSetById(id);

            return Response.ok(codes).build();
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }

    }


    @DELETE
    @Path("/{id}")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public Response deleteNACRSCodeSet(@PathParam("id") int id) {
        try {
            NACRSCodeSet codes = NACRSCodeSetDAO.getNACRSCodeSetById(id);

            NACRSCodeSetDAO.deleteNACRSCodeSet(codes);

            return Response.ok(codes).build();
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }
    }


    @POST
    @Path("/{code}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response addNewNACRSCodeSet(@PathParam("code") String code, NACRSCodeSet codes) {
        try {
            NACRSCodeSetDAO.createNewNACRSCodeSet(codes);
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }

        return Response.ok(codes).build();
    }


    @PUT
    @Path("/{code}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response updateNACRSCodeSet(NACRSCodeSet codes) {
        try {
            NACRSCodeSetDAO.updateNACRSCodeSet(codes);
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }

        return Response.ok(codes).build();
    }


    @GET
    @Path("count")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getCountOfCodeSet() {
        try {
            int count = NACRSCodeSetDAO.getCountOfCodeSet();

            return Response.ok(count).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }


}
