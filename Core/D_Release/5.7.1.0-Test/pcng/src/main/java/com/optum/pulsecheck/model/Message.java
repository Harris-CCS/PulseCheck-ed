package com.optum.pulsecheck.model;

import java.util.List;

import javax.xml.bind.annotation.XmlRootElement;

@XmlRootElement
public class Message {
	
	public static final String STATUS_UNACKNOWLEDGED = "U";
	public static final String STATUS_ACKNOWLEDGED = "A";
	public static final String STATUS_ARCHIVED = "I";
	
	private int id;
	private String status;
	private int folderId;
	private String folderName;
	private String messageDateTime;
	private String subject;
	private String body;
	private String senderName;
	private int senderUserId;
	private String senderDirectAddress;
	private List<MessageRecipient> recipients;
	private List<MessageAttachment> attachments;
	private String patientId;
	private String externalId;

	public Message() {
		
	}

	public int getId() {
		return id;
	}

	public void setId(int id) {
		this.id = id;
	}

	public String getStatus() {
		return status;
	}

	public void setStatus(String status) {
		this.status = status;
	}

	public int getFolderId() {
		return folderId;
	}

	public void setFolderId(int folderId) {
		this.folderId = folderId;
	}

	public String getFolderName() {
		return folderName;
	}

	public void setFolderName(String folderName) {
		this.folderName = folderName;
	}

	public String getMessageDateTime() {
		return messageDateTime;
	}

	public void setMessageDateTime(String messageDateTime) {
		this.messageDateTime = messageDateTime;
	}

	public String getSubject() {
		return subject;
	}

	public void setSubject(String subject) {
		this.subject = subject;
	}

	public String getBody() {
		return body;
	}

	public void setBody(String body) {
		this.body = body;
	}

	public String getSenderName() {
		return senderName;
	}

	public void setSenderName(String senderName) {
		this.senderName = senderName;
	}

	public int getSenderUserId() {
		return senderUserId;
	}

	public void setSenderUserId(int senderUserId) {
		this.senderUserId = senderUserId;
	}

	public String getSenderDirectAddress() {
		return senderDirectAddress;
	}

	public void setSenderDirectAddress(String senderDirectAddress) {
		this.senderDirectAddress = senderDirectAddress;
	}

	public List<MessageRecipient> getRecipients() {
		return recipients;
	}

	public void setRecipients(List<MessageRecipient> recipients) {
		this.recipients = recipients;
	}

	public List<MessageAttachment> getAttachments() {
		return attachments;
	}

	public void setAttachments(List<MessageAttachment> attachments) {
		this.attachments = attachments;
	}

	public String getPatientId() {
		return patientId;
	}

	public void setPatientId(String patientId) {
		this.patientId = patientId;
	}

	public String getExternalId() {
		return externalId;
	}

	public void setExternalId(String externalId) {
		this.externalId = externalId;
	}
	
}
