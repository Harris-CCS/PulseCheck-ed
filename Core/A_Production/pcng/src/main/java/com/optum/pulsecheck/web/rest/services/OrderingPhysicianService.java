package com.optum.pulsecheck.web.rest.services;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Produces;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.UserDAO;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.web.rest.presentation.DoctorInfo;
import com.optum.pulsecheck.web.rest.presentation.DoctorList;

import java.util.ArrayList;

@Path("orderingphysicians")
public class OrderingPhysicianService {
	public static final String ATTENDING = "Attending";
	public static final String ORDERING = "Ordering Only";
	public static final String ORDERS = "Orders";
	public static final String MEDSVC = "MedSvc";
	
	@GET
	@Path("/{searchtype}")
	@Produces(MediaType.APPLICATION_JSON)
	
	public DoctorList getOrderingPhysicians(@Context HttpServletRequest servletRequest,
											@PathParam("searchtype") String searchtype) {
		Session session = (Session) servletRequest.getAttribute("session");
		ArrayList<User> users = UserDAO.findOrderingPhysicians(session.getUser().getSiteId(), searchtype);
		ArrayList<DoctorInfo> drsList= new ArrayList<>();
		drsList.add(new DoctorInfo(ATTENDING,0));
		ArrayList<DoctorInfo> drsooList= new ArrayList<>();
		drsooList.add(new DoctorInfo(ORDERING,0));
		for (User user : users) {
			if (user.getType().equals(User.TYPE_ORDERING_PHYSICIAN)) {
				drsooList.add(new DoctorInfo(user.getFullName(),
											 user.getId()));
			} else {
				drsList.add(new DoctorInfo(user.getFullName(),
										   user.getId()));
			}
		}
		DoctorList list = new DoctorList(drsList,drsooList);
		return list;
	}	
}
