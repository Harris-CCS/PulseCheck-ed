package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.model.FlowsheetAssessment;

public class FlowsheetAssessmentDAO extends BaseDAO {

	private static FlowsheetAssessment populateFlowsheetAssessmentFromResultSet(ResultSet rs, FlowsheetAssessment.History lookup) throws SQLException {
		FlowsheetAssessment assessment = new FlowsheetAssessment();
		assessment.setId(rs.getInt("id"));
		assessment.setName(rs.getString("name"));
		assessment.setSite(rs.getInt("site"));
		assessment.setMeasurements(rs.getString("measurements"));
		assessment.setPosition(rs.getInt("position"));
		assessment.setStatus(rs.getString("status"));
		
		if (lookup == FlowsheetAssessment.History.SUMMARY || lookup == FlowsheetAssessment.History.MODIFIED) {
			assessment.setModifiedDate(rs.getString("modified_date"));
			assessment.setModifiedUser(UserDAO.getUserById(rs.getInt("modified_user")));
		}
		if (lookup == FlowsheetAssessment.History.SUMMARY || lookup == FlowsheetAssessment.History.FULL) {
			String sql = "SELECT ";
			if (lookup == FlowsheetAssessment.History.SUMMARY) {
				sql += "TOP 1 ";
			}
			sql += "* FROM flowsheet_assessments_history WHERE assess_id=? ORDER BY modified_date";
			List<FlowsheetAssessment> history = new ArrayList<>();
			try (Connection conn = getConnection();
					PreparedStatement stmt = conn.prepareStatement(sql);) {
				stmt.setInt(1, assessment.getId());
				try (ResultSet rs1 = stmt.executeQuery()) {
					while (rs1.next()) {
						if (lookup == FlowsheetAssessment.History.SUMMARY) {
							assessment.setCreatedDate(rs1.getString("modified_date"));
							assessment.setCreatedUser(UserDAO.getUserById(rs1.getInt("modified_user")));
						}
						else {
							FlowsheetAssessment oldAssessment = populateFlowsheetAssessmentFromResultSet(rs1, FlowsheetAssessment.History.MODIFIED);
							oldAssessment.setId(assessment.getId());
							history.add(oldAssessment);
						}
					}
				}
			}
			catch (SQLException e) {
				e.printStackTrace();
			}
			if (!history.isEmpty()) {
				assessment.setHistory(history);
			}
		}
		return assessment;
	}

    public static List<FlowsheetAssessment> getFlowsheetAssessments(int siteId, FlowsheetAssessment.History lookup) {
        String sql =  "SELECT * FROM flowsheet_assessments WHERE site=?"+ " ORDER BY position, name";

        List<FlowsheetAssessment> assessments = new ArrayList<>();
        try (Connection conn = getConnection();
        		PreparedStatement stmt = conn.prepareStatement(sql);) {
        	stmt.setInt(1, siteId);
            try (ResultSet rs = stmt.executeQuery();) {
            	while (rs.next()) {
            		assessments.add(populateFlowsheetAssessmentFromResultSet(rs, lookup));
            	}
            }
        }
        catch (SQLException e) {
        	e.printStackTrace();
        }
        return assessments;
    }
    
    public static FlowsheetAssessment getFlowsheetAssessmentById(int id, int siteId, FlowsheetAssessment.History lookup) {
    	String sql = "SELECT * FROM flowsheet_assessments WHERE id=? AND site=?";
    	try (Connection conn = getConnection();
    			PreparedStatement stmt = conn.prepareStatement(sql);) {
    		int count = 0;
    		stmt.setInt(++count, id);
    		stmt.setInt(++count, siteId);
    		try (ResultSet rs = stmt.executeQuery();) {
    			if (rs.next()) {
    				return populateFlowsheetAssessmentFromResultSet(rs, lookup);
    			}
    		}
    	}
    	catch (SQLException e) {
    		e.printStackTrace();
    	}
    	return null;
    }
    
    public static FlowsheetAssessment getFlowsheetAssessmentByName(String name, int siteId, FlowsheetAssessment.History lookup) {
        String sql = "SELECT * FROM flowsheet_assessments WHERE name=? AND site=?";
        try (Connection conn = getConnection();
            PreparedStatement stmt = conn.prepareStatement(sql)) {

            int count = 0;

            stmt.setString(++count, name);
            stmt.setInt(++count, siteId);

            try (ResultSet rs = stmt.executeQuery();) {
            	if (rs.next()) {
            		return populateFlowsheetAssessmentFromResultSet(rs, lookup);
            	}
            }
        }
        catch (SQLException e) {
            e.printStackTrace();
        }
        return null;
    }

    public static void updateFlowsheetAssessment(FlowsheetAssessment assessment) throws DAOException {
    	String sql = "UPDATE flowsheet_assessments SET name=?, measurements=?, position=?, status=?, modified_user=?, modified_date=DEFAULT WHERE id=?";
    	try (Connection conn = getConnection();
    			PreparedStatement stmt = conn.prepareStatement(sql);) {
    		int count = 0;
    		stmt.setString(++count, assessment.getName());
    		stmt.setString(++count, assessment.getMeasurements());
    		stmt.setInt(++count, assessment.getPosition());
    		stmt.setString(++count, assessment.getStatus());
    		stmt.setInt(++count, assessment.getModifiedUser().getId());
    		stmt.setInt(++count, assessment.getId());
    		stmt.executeUpdate();
    	}
    	catch (SQLException e) {
    		e.printStackTrace();
    		throw new DAOException(e.getMessage());
    	}
    }
    
    public static void createFlowsheetAssessment(FlowsheetAssessment assessment) throws DAOException {
    	String sql = "INSERT INTO flowsheet_assessments (name, site, measurements, position, status, modified_user) VALUES (?,?,?,?,?,?)";
    	try (Connection conn = getConnection();
    			PreparedStatement stmt = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);) {
    		int count = 0;
    		stmt.setString(++count, assessment.getName());
    		stmt.setInt(++count, assessment.getSite());
    		stmt.setString(++count, assessment.getMeasurements());
    		stmt.setInt(++count, assessment.getPosition());
    		stmt.setString(++count, assessment.getStatus());
    		stmt.setInt(++count, assessment.getModifiedUser().getId());
    		stmt.executeUpdate();
    		try (ResultSet rs = stmt.getGeneratedKeys()) {
    			if (rs.next()) {
    				assessment.setId(rs.getInt(1));
    			}
    		}
    	}
    	catch (SQLException e) {
    		e.printStackTrace();
    		throw new DAOException(e.getMessage());
    	}
    }

}
