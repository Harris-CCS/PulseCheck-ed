package com.optum.pulsecheck.web.rest.services;

import java.util.ArrayList;
import java.util.List;

import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.DiagnosisCodeDAO;
import com.optum.pulsecheck.model.DiagnosisCode;

@Path("/diagnosiscodes")
public class DiagnosisCodeService {

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<DiagnosisCode> getDiagnosisCodes(@QueryParam("searchString") String searchString,
			                                     @QueryParam("codeType") DiagnosisCode.Type codeType,
			                                     @QueryParam("resultLimit") int resultLimit) {
		List<DiagnosisCode.Type> codeTypes = new ArrayList<>();
		codeTypes.add(codeType);
		if (codeType.equals(DiagnosisCode.Type.ICD10)) {
			codeTypes.add(DiagnosisCode.Type.ICD10_CANADIAN);
		}
		List<DiagnosisCode> codes = DiagnosisCodeDAO.findDiagnosisCodes(searchString, codeTypes, resultLimit);
		return codes;
	}
}
