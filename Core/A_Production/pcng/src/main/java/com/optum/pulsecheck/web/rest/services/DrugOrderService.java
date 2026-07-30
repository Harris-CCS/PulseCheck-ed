package com.optum.pulsecheck.web.rest.services;

import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.DrugOrderDAO;
import com.optum.pulsecheck.model.DrugOrderInfo;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;

@Path("drugorder")
public class DrugOrderService {
	
	@GET
	@Path("/doseunits")
	@Produces(MediaType.APPLICATION_JSON)
	public List<DrugOrderInfo> getDoseUnits(@Context HttpServletRequest servletRequest, 
		   @QueryParam("age") int age,
		   @QueryParam("frequency") String freq,
		   @QueryParam("ndc") String ndc,
		   @QueryParam("order_id") String orderId) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();

		return DrugOrderDAO.findRestrictedDoseUnit(site.getId(), freq, age, orderId, ndc);
	}
	
	@GET
	@Path("/frequency")
	@Produces(MediaType.APPLICATION_JSON)
	public List<DrugOrderInfo> getFrequency(@Context HttpServletRequest servletRequest, 
		   @QueryParam("age") int age,
		   @QueryParam("dose") String dose,
		   @QueryParam("unit") String unit,
		   @QueryParam("ndc") String ndc,
		   @QueryParam("order_id") String orderId) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		
		return DrugOrderDAO.findRestrictedFrequency(site.getId(), dose, unit, age, orderId, ndc);
	}
	
	@GET
	@Path("/route")
	@Produces(MediaType.APPLICATION_JSON)
	public List<DrugOrderInfo> getRoute(@Context HttpServletRequest servletRequest, 
		   @QueryParam("age") int age,
		   @QueryParam("ndc") String ndc,
		   @QueryParam("order_id") String orderId) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		
		return DrugOrderDAO.findRestrictedRoute(site.getId(), age, orderId, ndc);
	}
	
	@GET
	@Path("/valid")
	@Produces(MediaType.APPLICATION_JSON)
	public boolean isValidOrder(@Context HttpServletRequest servletRequest, 
		   @QueryParam("age") int age,
		   @QueryParam("dose") String dose,
		   @QueryParam("unit") String unit,
		   @QueryParam("frequency") String freq,
		   @QueryParam("route") String route,
		   @QueryParam("ndc") String ndc,
		   @QueryParam("order_id") String orderId) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();		
		
		return DrugOrderDAO.checkOrderValidity(site.getId(), dose, unit, age, orderId, ndc, freq, route);
	}
}