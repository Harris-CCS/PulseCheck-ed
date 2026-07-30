package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Types;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.apache.commons.lang.StringUtils;

import com.optum.pulsecheck.model.Message;
import com.optum.pulsecheck.model.MessageAttachment;
import com.optum.pulsecheck.model.MessageRecipient;
import com.optum.pulsecheck.model.User;

public class MessageDAO extends BaseDAO {
	
	private static Message createMessageFromResultSet(ResultSet rs) {
		Message message = new Message();
		try {
			message.setId(rs.getInt("id"));
			message.setStatus(rs.getString("status"));
			message.setFolderId(rs.getInt("folder_id"));
			message.setFolderName(rs.getString("folder"));
			message.setMessageDateTime(rs.getString("message_datetime"));
			message.setSubject(rs.getString("subject"));
			message.setBody(rs.getString("body"));
			message.setSenderName(rs.getString("sender_name"));
			message.setSenderUserId(rs.getInt("sender_user_id"));
			message.setSenderDirectAddress(rs.getString("sender_direct_address"));
			message.setRecipients(getMessageRecipients(message.getId()));
			message.setAttachments(getMessageAttachments(message.getId()));
			message.setPatientId(rs.getString("patient_id"));
			message.setExternalId(rs.getString("external_id"));
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return message;
	}
	
	public static Message getMessageById(int messageId) {
		String sql = "SELECT *, '' AS status, '' AS folder FROM messages WHERE id = ?";
		try (Connection conn = getConnection();
			 PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, messageId);
			ResultSet rs = stmt.executeQuery();
			if (rs.next()) {
				return createMessageFromResultSet(rs);
			}
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}		
		return null;
	}
	
	public static List<Message> getMessages(User user, String status, String folder, ResultsOptions resultsOptions) {
		List<Message> messages = new ArrayList<>();
		String sql = "SELECT";
		if (resultsOptions.getLimit() > 0) {
			sql = sql + " TOP " + resultsOptions.getLimit();
		}
		sql = sql + " m.*, mf.id AS folder_id, mf.folder, mf.status FROM messages AS m JOIN message_folders AS mf ON (m.id = mf.message_id)"
		          + " WHERE mf.folder = ? AND (mf.user_id = ? OR mf.direct_address = ?)";
		if (status != null) {
			sql += " AND status = ?";
		}
		Map<String, String> validSorts = new HashMap<>();
		validSorts.put("datetime", "m.message_datetime");
		validSorts.put("sender", "ISNULL(m.sender_name,'')+ISNULL(m.sender_direct_address,'')");
		validSorts.put("subject", "m.subject");
		validSorts.put("status", "CASE mf.status WHEN '" + Message.STATUS_UNACKNOWLEDGED + "' THEN 0 WHEN '" + Message.STATUS_ACKNOWLEDGED + "' THEN 1 WHEN '" + Message.STATUS_ARCHIVED + "' THEN 3 ELSE 9 END");
		List<String> orderBy = new ArrayList<>();
		for (ResultsSort sort : resultsOptions.getSorts()) {
			if (validSorts.containsKey(sort.getField())) {
				orderBy.add(validSorts.get(sort.getField()) + " " + sort.getOrder());
			}
		}
		if (orderBy.size() > 0) {
			sql += " ORDER BY " + StringUtils.join(orderBy.toArray(), ", ");
		}
		try (Connection conn = getConnection();
		     PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, folder);
			stmt.setInt(++count, user.getId());
			stmt.setString(++count, user.getDirectAddress());
			if (status != null) {
				stmt.setString(++count, status);
			}
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				messages.add(createMessageFromResultSet(rs));
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return messages;
	}
	
	public static List<MessageRecipient> getMessageRecipients(int messageId) {
		List<MessageRecipient> messageRecipients = new ArrayList<>();
		String sql = "SELECT * FROM message_recipients WHERE message_id = ?";
		try (Connection conn = getConnection();
		     PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, messageId);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				MessageRecipient recipient = new MessageRecipient();
				recipient.setName(rs.getString("name"));
				recipient.setUserId(rs.getInt("user_id"));
				recipient.setDirectAddress(rs.getString("direct_address"));
				messageRecipients.add(recipient);
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return messageRecipients;
	}

	public static List<MessageAttachment> getMessageAttachments(int messageId) {
		List<MessageAttachment> attachments = new ArrayList<>();
		String sql = "SELECT * FROM message_attachments WHERE message_id = ?";
		try (Connection conn = getConnection();
		     PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setInt(1, messageId);
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				MessageAttachment attachment = new MessageAttachment();
				attachment.setId(rs.getInt("id"));
				attachment.setExternalId(rs.getString("external_id"));
				attachment.setMimeType(rs.getString("mime_type"));
				attachment.setContent(rs.getString("content"));
				attachment.setGenerate(rs.getBoolean("generate"));
				attachments.add(attachment);
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return attachments;
	}
	
	public static void createMessage(Message message) throws DAOException {
		String sql = "INSERT INTO messages (subject, body, sender_name, sender_user_id, sender_direct_address, patient_id, external_id)"
		           + " VALUES (?, ?, ?, ?, ?, ?, ?)";
		Connection conn = getConnection();
		DAOException daoExcep = null;
		try (PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
			conn.setAutoCommit(false);
			int count = 0;
			stmt.setString(++count, message.getSubject());
			stmt.setString(++count, message.getBody());
			stmt.setString(++count, message.getSenderName());
			stmt.setInt(++count, message.getSenderUserId());
			stmt.setString(++count, message.getSenderDirectAddress());
			stmt.setString(++count, message.getPatientId());
			stmt.setString(++count, message.getExternalId());
			stmt.executeUpdate();
			ResultSet generatedKeys = stmt.getGeneratedKeys();
			if (generatedKeys.next()) {
				message.setId(generatedKeys.getInt(1));
			}
			if (message.getRecipients() != null && message.getRecipients().size() > 0) {
				createMessageRecipients(message, conn);
			}
			if (message.getAttachments() != null && message.getAttachments().size() > 0) {
				createMessageAttachments(message, conn);
			}
			addMessageToFolders(message, conn);
			conn.commit();
		} catch (SQLException e) {
			e.printStackTrace();
			if (conn != null) {
	            try {
	                conn.rollback();
	            } catch(SQLException rbExcep) {
	    			rbExcep.printStackTrace();
	            }
	        }
			daoExcep = new DAOException(e.getMessage());
		}
		finally {
	        if (conn != null) {
	        	try {
					conn.setAutoCommit(true);
					conn.close();
				} catch (SQLException e) {
					// TODO Auto-generated catch block
					e.printStackTrace();
				}
	        }
	    }
		if (daoExcep != null) {
			throw daoExcep;
		}
	}
	
	public static void createMessageRecipients(Message message, Connection conn) throws SQLException {
		String sql = "INSERT INTO message_recipients (message_id, name, user_id, direct_address)"
				   + " VALUES (?, ?, ?, ?)";
		for (MessageRecipient recipient: message.getRecipients()) {
			try (PreparedStatement stmt = conn.prepareStatement(sql);) {
				int count = 0;
				stmt.setInt(++count, message.getId());
				stmt.setString(++count, recipient.getName());
				stmt.setInt(++count, recipient.getUserId());
				stmt.setString(++count, recipient.getDirectAddress());
				stmt.executeUpdate();
			}
		}
	}
	
	public static void createMessageAttachments(Message message, Connection conn) throws SQLException {
		String sql = "INSERT INTO message_attachments (message_id, external_id, mime_type, content, generate)"
				   + " VALUES (?, ?, ?, ?, ?)";
		for (MessageAttachment attachment: message.getAttachments()) {
			try (PreparedStatement stmt = conn.prepareStatement(sql);) {
				int count = 0;
				stmt.setInt(++count, message.getId());
				stmt.setString(++count, attachment.getExternalId());
				stmt.setString(++count, attachment.getMimeType());
				stmt.setString(++count, attachment.getContent());
				stmt.setBoolean(++count, attachment.isGenerate());
				stmt.executeUpdate();
			}
		}
	}
	
	public static void addMessageToFolders(Message message, Connection conn) throws SQLException {
		int folderId = 0;
		String sql = "INSERT INTO message_folders (message_id, folder, status, user_id, direct_address)"
				   + " VALUES (?, ?, ?, ?, ?)";
		if (message.getSenderUserId() > 0) {
			// message was sent by PulseCheck user
			message.setFolderName("sent");
			try (PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
				int count = 0;
				stmt.setInt(++count, message.getId());
				stmt.setString(++count, message.getFolderName());
				stmt.setString(++count, Message.STATUS_ACKNOWLEDGED);
				stmt.setInt(++count, message.getSenderUserId());
				if (message.getSenderDirectAddress() != null && message.getSenderDirectAddress().length() > 0) {
					stmt.setString(++count, message.getSenderDirectAddress());
				}
				else {
					stmt.setNull(++count, Types.VARCHAR);
				}
				stmt.executeUpdate();
				ResultSet generatedKeys = stmt.getGeneratedKeys();
				if (generatedKeys.next()) {
					folderId = generatedKeys.getInt(1);
				}
			}
			for (MessageRecipient recipient: message.getRecipients()) {
				if (recipient.getUserId() > 0) {
					try (PreparedStatement stmt = conn.prepareStatement(sql);) {
						int count = 0;
						stmt.setInt(++count, message.getId());
						stmt.setString(++count, "inbox");
						stmt.setString(++count, Message.STATUS_UNACKNOWLEDGED);
						stmt.setInt(++count, message.getSenderUserId());
						if (message.getSenderDirectAddress().length() > 0) {
							stmt.setString(++count, message.getSenderDirectAddress());
						}
						else {
							stmt.setNull(++count, Types.VARCHAR);
						}
						stmt.executeUpdate();
					}
				}
			}
		}
		else {
			// message was received from outside of PulseCheck
			message.setFolderName("inbox");
			for (MessageRecipient recipient: message.getRecipients()) {
				if (recipient.getDirectAddress().length() > 0) {
					try (PreparedStatement stmt = conn.prepareStatement(sql);) {
						int count = 0;
						stmt.setInt(++count, message.getId());
						stmt.setString(++count, message.getFolderName());
						stmt.setString(++count, Message.STATUS_UNACKNOWLEDGED);
						stmt.setNull(++count, Types.INTEGER);
						stmt.setString(++count, recipient.getDirectAddress());
						stmt.executeUpdate();
					}
				}
			}
		}
		if (folderId > 0) {
			message.setFolderId(folderId);
		}
	}
	
	public static void updateMessageStatus(Message message) {
		String sql = "UPDATE message_folders SET status = ? WHERE id = ?";
		try (Connection conn = getConnection();
			PreparedStatement stmt = conn.prepareStatement(sql);) {
			int count = 0;
			stmt.setString(++count, message.getStatus());
			stmt.setInt(++count, message.getFolderId());
			stmt.executeUpdate();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
	}
	
}
