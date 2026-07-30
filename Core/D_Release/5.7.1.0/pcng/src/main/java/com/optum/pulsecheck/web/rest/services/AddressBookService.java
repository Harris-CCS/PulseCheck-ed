package com.optum.pulsecheck.web.rest.services;

import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.Path;
import javax.ws.rs.Produces;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.dao.AddressBookDAO;
import com.optum.pulsecheck.model.Contact;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;

@Path("addressbook")
public class AddressBookService {
	
	@GET
	@Path("/contacts")
	@Produces(MediaType.APPLICATION_JSON)
	public List<Contact> getContacts(@Context HttpServletRequest servletRequest, 
			@QueryParam("name") String name,
			@QueryParam("requireDirectAddress") boolean requireDirectAddress,
			@QueryParam("resultLimit") int resultLimit) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
		List<Contact> contacts = AddressBookDAO.findContactsByName(site, name, resultLimit, requireDirectAddress);
		return contacts;
	}
}
