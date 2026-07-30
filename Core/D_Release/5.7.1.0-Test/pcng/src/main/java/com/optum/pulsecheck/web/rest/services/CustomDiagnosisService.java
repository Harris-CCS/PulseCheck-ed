package com.optum.pulsecheck.web.rest.services;


import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;

import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.ResultsFilter;
import com.optum.pulsecheck.dao.ResultsOptions;
import com.optum.pulsecheck.model.CustomDiagnosis;
import com.optum.pulsecheck.dao.CustomDiagnosisDAO;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;


import java.util.ArrayList;
import java.util.List;


@Path("customdiagnosis")
public class CustomDiagnosisService {

    @POST
    @Path("/{id}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response createCustomDiagnosis(@PathParam("id") String code, CustomDiagnosis diagnosis){
        try {
            CustomDiagnosisDAO.createNewCustomDiagnosis(diagnosis);
        }
        catch( DAOException e) {
            return Response.serverError().build();
        }

        return Response.ok(diagnosis).build();
    }

    @PUT
    @Path("/{id}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response updateCustomDiagnosis(@PathParam("id") String code, CustomDiagnosis diagnosis){
        CustomDiagnosisDAO.updateCustomDiagnosis(diagnosis);
        return Response.ok(diagnosis).build();
    }

    @GET
    @Path("/{id}")
    @Produces(MediaType.APPLICATION_JSON)
    public CustomDiagnosis getCustomDiagnosisByCode(@PathParam("id") String code) {
        return CustomDiagnosisDAO.getCustomDiagnosisByCode(code);
    }

    @GET
    @Path("search")
    @Produces(MediaType.APPLICATION_JSON)
    public List<CustomDiagnosis> searchCustomDiagnosis(@Context HttpServletRequest servletRequest,
           @QueryParam("code") String code,
           @QueryParam("search-criteria-code") String codeFilter,
           @QueryParam("description") String description,
           @QueryParam("search-criteria-description") String descriptionFilter,
           @QueryParam("statusFilter") String statusFilter,
           @QueryParam("resultLimit") int resultLimit) {

        if (resultLimit < 1) {
            resultLimit = 250;
        }

        if (code == null && description == null) {
            return null;
        }

        if (code != null) {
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

        if (description != null) {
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


        try {
           ResultsOptions resultsOptions = new ResultsOptions();
           resultsOptions.setLimit(resultLimit);


           // Show inactive checkbox is not set,  so show only active entries
           if (statusFilter.equalsIgnoreCase("false")) {

               List<ResultsFilter> filters = new ArrayList<>();
               ResultsFilter filterByActiveOnly = new ResultsFilter();
               filterByActiveOnly.setField("status");
               filterByActiveOnly.setField(ResultsFilter.ACTIVE);
               filters.add(filterByActiveOnly);

               resultsOptions.setFilters(filters);
           }


           return CustomDiagnosisDAO.searchForCustomDiagnosisByCodeOrName(code, description, resultsOptions);

        } catch (DAOException e) {
            e.printStackTrace();
            return null;
        }
    }

    @GET
    @Path("/extract")
    @Produces("application/vnd.ms-excel")
    public static Response getExtractOfCustomDiagnosisCodeSet(@Context HttpServletRequest servletRequest) {
        Session session = (Session) servletRequest.getAttribute("session");
        Site site = session.getSite();

        String title = site.getOptions().getSetting("custom_diagnosis_title");

        if (title == null) {
            title = "Custom Diagnosis Code Set";
        }

        List<CustomDiagnosis> diagnoses = CustomDiagnosisDAO.extractCustomDiagnosisCodeSet();

        StringBuilder csv = new StringBuilder();

        String delimiter = "\t";
        csv.append(title).append(" Code").append(delimiter)
                         .append("Description").append(delimiter)
                         .append("Status")
                         .append("\n");

        for (CustomDiagnosis diagnosis : diagnoses) {
            csv.append(diagnosis.toCSV(delimiter));
        }

        String filename = title + "_Extract.xls";
        filename = filename.replaceAll("\\s+", "_");
        return Response.ok(csv.toString()).header("Content-Disposition", "attachment; filename=" + filename).build();
    }


    @GET
    @Path("/count")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getTotalCount() {

        int total = CustomDiagnosisDAO.getTotalDiagnosisCount();

        if (total == -1) {
            return Response.serverError().build();
        }

        return Response.ok(total).build();
    }

}
