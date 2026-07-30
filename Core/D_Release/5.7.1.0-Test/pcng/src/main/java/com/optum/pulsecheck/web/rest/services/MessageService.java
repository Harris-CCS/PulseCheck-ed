package com.optum.pulsecheck.web.rest.services;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.POST;
import javax.ws.rs.PUT;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Produces;
import javax.ws.rs.Consumes;
import javax.ws.rs.QueryParam;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;
import javax.ws.rs.core.Response;

import org.apache.commons.lang.StringUtils;

import com.optum.pulsecheck.dao.DAOException;
import com.optum.pulsecheck.dao.MedicalRecordDAO;
import com.optum.pulsecheck.dao.MessageDAO;
import com.optum.pulsecheck.dao.ResultsOptions;
import com.optum.pulsecheck.dao.ResultsSort;
import com.optum.pulsecheck.dao.InterfaceQueueDAO;
import com.optum.pulsecheck.model.MedicalRecordEntry;
import com.optum.pulsecheck.model.MedicalRecordEntrySection;
import com.optum.pulsecheck.model.MedicalRecordEntrySubSection;
import com.optum.pulsecheck.model.MedicalRecordEntryTypeNum;
import com.optum.pulsecheck.model.Message;
import com.optum.pulsecheck.model.MessageAttachment;
import com.optum.pulsecheck.model.MessageRecipient;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.User;

@Path("messages")
public class MessageService {
	
	@POST
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	@Consumes(MediaType.APPLICATION_JSON)
	public Response newMessage(@Context HttpServletRequest servletRequest, Message message) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		Site site = session.getSite();
		message.setSenderUserId(user.getId());
		message.setSenderDirectAddress(user.getDirectAddress());
		message.setSenderName(user.getFullName());
		message.setExternalId(UUID.randomUUID().toString());
		try {
			MessageDAO.createMessage(message);
		} catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}
		if (message.getPatientId() != null && message.getPatientId().length() == 14) {
			List<MedicalRecordEntry> entries = new ArrayList<>();
			List<String> recipients = new ArrayList<>();
			for (MessageRecipient recipient : message.getRecipients()) {
				recipients.add(recipient.getName() + " (" + recipient.getDirectAddress() + ")");
			}
			
			String data = "^s=Recipients: " + StringUtils.join(recipients, ", ");

			List<MessageAttachment> messageAttachments = message.getAttachments();
			if (messageAttachments != null) {
				List<String> attachments = new ArrayList<>();
				for (MessageAttachment attachment : messageAttachments) {
					if (attachment.getMimeType().equals("application/ccd+xml")) {
						attachments.add("CCD");
					}
					else {
						attachments.add("other attachment type");
					}
				}
				data += "<LF>Attachments: " + StringUtils.join(attachments, ", ");
			}
			entries.add(
				new MedicalRecordEntry(
					MedicalRecordEntryTypeNum.DIRECT_MESSAGE,
					MedicalRecordEntrySection.ADMIN,
					MedicalRecordEntrySubSection.DIRECT_MESSAGE,
					user.getId(),
					null,
					data
				)
			);
			MedicalRecordDAO.writeMedicalRecordLines(entries, message.getPatientId(), site);
		}
		InterfaceQueueDAO.writeInterfaceQueueFile(message, "direct", message.getExternalId() + ".xml", site);
		return Response.ok(message).build();
	}
	
	@POST
	@Path("/external")
	@Produces(MediaType.APPLICATION_XML)
	@Consumes(MediaType.APPLICATION_XML)
	public Response newReceivedDirectMessage(Message message) {
		try {
			MessageDAO.createMessage(message);
		} catch (DAOException e) {
			e.printStackTrace();
			return Response.serverError().build();
		}
		return Response.ok(message).build();
	}
	
	@PUT
	@Path("/{id}")
	@Consumes(MediaType.APPLICATION_JSON)
	public Response updateMessageStatus(@PathParam("id") int id, Message message) {
		MessageDAO.updateMessageStatus(message);
		return Response.ok().build();
	}
	
	@GET
	@Path("/{id}")
	@Produces(MediaType.APPLICATION_JSON)
	public Message getMessage(@PathParam("id") int id) {
		return MessageDAO.getMessageById(id);
	}
	
	@GET
	@Path("/")
	@Produces(MediaType.APPLICATION_JSON)
	public List<Message> getReceivedMessages(@Context HttpServletRequest servletRequest, 
			@QueryParam("folder") String folder,
			@QueryParam("status") String status,
			@QueryParam("resultLimit") int resultLimit,
			@QueryParam("sortField") String sortField,
			@QueryParam("sortOrder") String sortOrder) {
		Session session = (Session) servletRequest.getAttribute("session");
		User user = session.getUser();
		if (folder == null) {
			folder = "inbox";
		}
		if (sortField == null) {
			sortField = "datetime";
		}
		if (sortOrder == null) {
			sortOrder = ResultsSort.Order.DESCENDING;
		}
		ResultsOptions resultsOptions = new ResultsOptions();
		resultsOptions.setLimit(resultLimit);
		resultsOptions.getSorts().add(new ResultsSort(sortField, sortOrder));
		List<Message> messages = MessageDAO.getMessages(user, status, folder, resultsOptions);
		return messages;
	}
	
}

