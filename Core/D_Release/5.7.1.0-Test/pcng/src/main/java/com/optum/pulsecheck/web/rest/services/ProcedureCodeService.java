package com.optum.pulsecheck.web.rest.services;

import java.util.List;

import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.ProcedureCodeDAO;
import com.optum.pulsecheck.model.ProcedureCode;

@Path("/procedurecodes")
public class ProcedureCodeService {
	
	@GET
	@Path("/{code}")
	@Produces(MediaType.APPLICATION_JSON)
	public ProcedureCode getProcedureCode(@PathParam("code") String code) {
		return ProcedureCodeDAO.getProcedureCode(code);
	}

	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<ProcedureCode> getProcedureCodes(
			@QueryParam("search") String search,
			@QueryParam("resultLimit") int limit
			) {
		
		return ProcedureCodeDAO.findProcedureCodes(search, limit);
	}
	
}
