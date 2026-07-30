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
 * Created by zsyed1 on 1/6/15.
 */

@Path("preferreddiagnosis")
public class PreferredDiagnosisService {

    @GET
    @Path("search")
    @Produces(MediaType.APPLICATION_JSON)
    public List<PreferredDiagnosis> searchPreferredDiagnosis(@Context HttpServletRequest servletRequest,
                                                       @QueryParam("code") String code,
                                                       @QueryParam("search-criteria-code") String codeFilter,
                                                       @QueryParam("description") String description,
                                                       @QueryParam("search-criteria-preferred-description") String descriptionFilter,
                                                       @DefaultValue("false") @QueryParam("cs_icd9") String icd9,
                                                       @DefaultValue("false") @QueryParam("cs_icd10") String icd10,
                                                       @DefaultValue("false") @QueryParam("cs_custom") String icdCustom,
                                                       @DefaultValue("250")@QueryParam("resultLimit") int resultLimit) {

        List<CodeSystem> codeSystems = new ArrayList<>();

        if (icd9.equalsIgnoreCase("true")) {
            codeSystems.add(new CodeSystem(CodeSystem.ICD9));
        }

        if (icd10.equalsIgnoreCase("true")) {
            codeSystems.add(new CodeSystem(CodeSystem.ICD10));
            codeSystems.add(new CodeSystem(CodeSystem.ICD10CA));
        }

        if (icdCustom.equalsIgnoreCase("true")) {
            codeSystems.add(new CodeSystem(CodeSystem.CUSTOM_DIAGNOSIS));
        }

        if (codeSystems.size() == 0) {
            return new ArrayList<PreferredDiagnosis>();
        }


        if (code == null && description == null) {
            return new ArrayList<PreferredDiagnosis>();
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

            return PreferredDiagnosisDAO.searchByCodeOrName(code, description, codeSystems, resultsOptions);

        } catch (DAOException e) {
            e.printStackTrace();
        }
        return null;
    }


    @GET
    @Path("/{id}")
    @Produces(MediaType.APPLICATION_JSON)
    public Response getPreferredDiagnosis(@PathParam("id") int id) {
        try {
            PreferredDiagnosis diagnosis = PreferredDiagnosisDAO.getPreferredDiagnosisById(id);

            return Response.ok(diagnosis).build();
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }

    }

    @DELETE
    @Path("/{id}")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public Response deletePreferredDiagnosis(@PathParam("id") int id) {
        try {
            PreferredDiagnosis diagnosis = PreferredDiagnosisDAO.getPreferredDiagnosisById(id);

            PreferredDiagnosisDAO.deletePreferredDiagnosis(diagnosis);

            return Response.ok(diagnosis).build();
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }
    }


    @POST
    @Path("/{code}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response addNewPreferredDiagnosis(@PathParam("code") String code, PreferredDiagnosis diagnosis) {
        try {
            PreferredDiagnosisDAO.createNewPreferredDiagnosis(diagnosis);
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }

        return Response.ok(diagnosis).build();
    }



    @PUT
    @Path("/{code}")
    @Produces(MediaType.APPLICATION_JSON)
    @Consumes(MediaType.APPLICATION_JSON)
    public Response updatePreferredDiagnosis(@PathParam("code") String code, PreferredDiagnosis diagnosis) {
        try {
            PreferredDiagnosisDAO.updatePreferredDiagnosis(diagnosis);
        } catch (DAOException e) {
            e.printStackTrace();
            return Response.serverError().build();
        }

        return Response.ok(diagnosis).build();
    }


    @GET
    @Path("extract")
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces("application/vnd.ms-excel")
    public static Response getExtractOfPreferredDiagnosisCodeSet(@Context HttpServletRequest servletRequest,
                                                                 @QueryParam("cs_icd9") String icd9,
                                                                 @QueryParam("cs_icd10") String icd10,
                                                                 @QueryParam("cs_custom") String icdCustom) {

        List<CodeSystem> codeSystems = new ArrayList<>();

        if (icd9.equalsIgnoreCase("true")) {
            codeSystems.add(new CodeSystem(CodeSystem.ICD9));
        }

        if (icd10.equalsIgnoreCase("true")) {
            codeSystems.add(new CodeSystem(CodeSystem.ICD10));
            codeSystems.add(new CodeSystem(CodeSystem.ICD10CA));
        }

        if (icdCustom != null && icdCustom.equalsIgnoreCase("true")) {
            codeSystems.add(new CodeSystem(CodeSystem.CUSTOM_DIAGNOSIS));
        }

        if (codeSystems.size() == 0) {
            // No checkboxes were selected, search ALL
            codeSystems.add(new CodeSystem(CodeSystem.ICD9));
            codeSystems.add(new CodeSystem(CodeSystem.ICD10));
            codeSystems.add(new CodeSystem(CodeSystem.ICD10CA));
            codeSystems.add(new CodeSystem(CodeSystem.CUSTOM_DIAGNOSIS));
        }


        try {
            List<PreferredDiagnosis> diagnoses = PreferredDiagnosisDAO.extractPreferredDiagnosisCodeSet(codeSystems);

            // Fetch all code systems possible first, so we don't have to pull the name from the database on the toCSV methods on each object
            List<CodeSystem> codeSystemsChoices = new ArrayList<>();

            codeSystemsChoices.add(CodeSystemDAO.loadCodeSystemById(CodeSystem.ICD9));
            codeSystemsChoices.add(CodeSystemDAO.loadCodeSystemById(CodeSystem.ICD10));
            codeSystems.add(new CodeSystem(CodeSystem.ICD10CA));

            Session session = (Session) servletRequest.getAttribute("session");
            Site site = session.getSite();

            CodeSystem customDiagnosisCodeSystem = new CodeSystem(CodeSystem.CUSTOM_DIAGNOSIS);
            customDiagnosisCodeSystem.setDisplay(site.getOptions().getSetting("custom_diagnosis_title"));
            customDiagnosisCodeSystem.setName(site.getOptions().getSetting("custom_diagnosis_title"));

            codeSystemsChoices.add(customDiagnosisCodeSystem);



            StringBuilder csv = new StringBuilder();

            String delimiter = "\t";

            csv.append("Code").append(delimiter)
                    .append("Description").append(delimiter)
                    .append("Type").append(delimiter)
                    .append("SNOMED")
                    .append("\n");

            for (PreferredDiagnosis diagnosis : diagnoses) {
                csv.append(diagnosis.toCSV(delimiter, codeSystemsChoices));
            }

            String filename = "Preferred_Diagnosis_Code_Set_Extract.xls";

            return Response.ok(csv.toString()).header("Content-Disposition", "attachment; filename=" + filename).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }


    }


    @GET
    @Path("count")
    @Produces(MediaType.APPLICATION_JSON)
    public static Response getCountOfCodeSet() {
        try {
            int count = PreferredDiagnosisDAO.getCountOfCodeSet();

            return Response.ok(count).build();
        } catch (DAOException e) {
            return Response.serverError().build();
        }
    }

}
