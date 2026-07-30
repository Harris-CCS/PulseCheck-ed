package com.optum.pulsecheck.web.rest.services;

import com.optum.pulsecheck.dao.*;
import com.optum.pulsecheck.model.CodeSystem;
import com.optum.pulsecheck.model.ICD;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.*;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import java.util.ArrayList;
import java.util.List;

/**
 * Created by zsyed1 on 1/9/15.
 */
@Path("icd")
public class ICDService {

    @GET
    @Path("search")
    @Produces(MediaType.APPLICATION_JSON)
    public List<ICD> search (@Context HttpServletRequest httpServletRequest
                            ,@QueryParam("code") String code,
                             @QueryParam("search-criteria-code") String codeFilter,
                             @QueryParam("description") String description,
                             @QueryParam("search-criteria-description") String descriptionFilter,
                             @DefaultValue("false") @QueryParam("cs_icd9") String icd9,
                             @DefaultValue("false") @QueryParam("cs_icd10") String icd10,
                             @DefaultValue("false") @QueryParam("cs_custom") String icdCustom,
                             @DefaultValue("true") @QueryParam("show_inactives") String showInactives,
                             @DefaultValue("250") @QueryParam("resultLimit") int resultLimit) {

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

            List<ResultsFilter> resultsFilters = new ArrayList<>();

            if (showInactives.equalsIgnoreCase("true")) {

                ResultsFilter inactiveStatusFilter = new ResultsFilter();
                inactiveStatusFilter.setField("status");
                inactiveStatusFilter.setFilter(ResultsFilter.INACTIVE);

                resultsFilters.add(inactiveStatusFilter);
            }
            ResultsFilter activeStatusFilter = new ResultsFilter();
            activeStatusFilter.setField("status");
            activeStatusFilter.setFilter(ResultsFilter.ACTIVE);

            resultsFilters.add(activeStatusFilter);
            resultsOptions.setFilters(resultsFilters);

            return ICDDAO.searchICDByCodeOrName(code, description, codeSystems, resultsOptions);

        } catch (DAOException e) {
            e.printStackTrace();
        }
        return null;

    }

}
