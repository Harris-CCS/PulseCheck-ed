package com.optum.pulsecheck.dao;

import java.sql.*;
import java.util.List;
import java.util.ArrayList;

import com.optum.pulsecheck.model.Complaint;
import com.optum.pulsecheck.model.ComplaintCode;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;
import org.apache.cxf.sts.request.ReceivedToken;

public class ComplaintDAO extends BaseDAO{

    public static Complaint updateComplaint(Complaint complaint) throws DAOException {

        String sql = "UPDATE complaints SET name = ?, status = ?, user_change = ?, date_change = SYSDATETIMEOFFSET()" +
                        " WHERE id = ? AND site = ?";


        try(Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {

            int counter = 0;
            statement.setString(++counter, complaint.getName());
            statement.setString(++counter, complaint.getStatus());
            statement.setInt(++counter, complaint.getUserChange());

            statement.setInt(++counter, complaint.getId());
            statement.setInt(++counter, complaint.getSite());

            statement.executeUpdate();

            List<ComplaintCode> codes = ComplaintCodeDAO.getCodesByComplaintId(complaint.getId());

            if (complaint.getCodes() != null && complaint.getCodes().size() > 0) {
                for (ComplaintCode code : complaint.getCodes()) {
                    if (codes.contains(code)) {
                        codes.remove(code);
                        code.setSite(complaint.getSite());

                        ComplaintCodeDAO.updateCode(code);
                    }
                    else {
                        code.setSite(complaint.getSite());
                        ComplaintCodeDAO.createCode(code);
                    }
                }
            }

            for (ComplaintCode deletedCode : codes) {
                ComplaintCodeDAO.deleteCode(deletedCode);
            }

            return ComplaintDAO.findComplaintById(complaint.getId());

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }


    public static Complaint findComplaintById(int id) throws DAOException {
        String sql = "SELECT complaints.*," +
                    " drs.first as drs_add_first, drs.last as drs_add_last, drs2.first as drs_chg_first, drs2.last as drs_chg_last" +
                " FROM complaints" +
                " LEFT JOIN drs ON drs.num = complaints.user_add" +
                " LEFT JOIN drs AS drs2 ON drs2.num = complaints.user_change" +
                " WHERE complaints.id = ?";

        try(Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);) {
            int counter = 0;

            statement.setInt(++counter, id);

            ResultSet rs = statement.executeQuery();
            if (rs.next()) {
                Complaint complaint = createComplaintFromResultSet(rs);
                rs.close();
                return complaint;
            } else {
                rs.close();
                return null;
            }
        }
        catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

	public static Complaint createComplaint(Complaint complaint) throws DAOException{
        String sql = "INSERT INTO complaints (name, status, site, date_add, user_add, user_change)" +
                " VALUES(?, ?, ?, SYSDATETIMEOFFSET(), ?, 0)";
        String selectSql = "SELECT * FROM complaints WHERE name = ? AND site = ?";

        try (Connection connection = getConnection();
            PreparedStatement statement = connection.prepareStatement(sql);
            PreparedStatement selectStatement = connection.prepareStatement(selectSql);) {

            int counter = 0;
            statement.setString(++counter, complaint.getName());
            statement.setString(++counter, complaint.getStatus());
            statement.setInt(++counter, complaint.getSite());
            statement.setInt(++counter, complaint.getUserAdd());

            statement.execute();

            counter = 0;
            selectStatement.setString(++counter, complaint.getName());
            selectStatement.setInt(++counter, complaint.getSite());

            ResultSet rs = selectStatement.executeQuery();

            rs.next();

            complaint.setId(rs.getInt("id"));
            complaint.setDateAdd(rs.getString("date_add"));

            if (complaint.getCodes() != null && complaint.getCodes().size() > 0) {
                for (ComplaintCode code : complaint.getCodes()) {

                    code.setComplaintId(complaint.getId());
                    code.setSite(complaint.getSite());

                    ComplaintCodeDAO.createCode(code);
                }
            }
            complaint = createComplaintFromResultSet(rs);

            rs.close();
            return complaint;

        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }

    }


	public static List<Complaint> findComplaintsByName(int siteId, String name, int resultLimit) {
		Site site = SiteDAO.findSiteByNumber(siteId);
		return findComplaintsByName(site, name, resultLimit);
	}
	
	public static List<Complaint> findComplaintsByName(Site site, String name, int resultLimit) {
		List<Complaint> complaints = new ArrayList<>();
		String sql = "SELECT";
		if (resultLimit > 0) {
			sql += " TOP " + resultLimit;
		}
		sql += " * FROM complaints WHERE site = ? AND status <> ? AND name LIKE ? ORDER BY name";
		try (Connection conn = getConnection();
		     PreparedStatement stmt = conn.prepareStatement(sql);) {

            int counter = 0;

			stmt.setInt(++counter, site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.COMPLAINT));
			stmt.setString(++counter, Complaint.STATUS_INACTIVE);
			stmt.setString(++counter, "%" + name + "%");
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				complaints.add(createComplaintFromResultSet(rs));
			}
			conn.close();
		} catch (SQLException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
		return complaints;
	}

    public static Complaint findComplaintByName(String name, int site) throws DAOException {
        String sql = "SELECT * FROM complaints WHERE name = ? AND site = ?";

        try (Connection connection = getConnection();
             PreparedStatement statement = connection.prepareStatement(sql);
            ){

               int counter = 0;
               statement.setString(++counter, name);
               statement.setInt(++counter, site);

                ResultSet rs = statement.executeQuery();

                Complaint complaint = createComplaintFromResultSet(rs);

                rs.close();

                return complaint;
        } catch (SQLException e) {
            e.printStackTrace();
            throw new DAOException(e.getMessage());
        }
    }

    private static Complaint createComplaintFromResultSet(ResultSet rs) {
        Complaint complaint = new Complaint();

        try {
            complaint.setId(rs.getInt("id"));
            complaint.setName(rs.getString("name"));
            complaint.setStatus(rs.getString("status"));
            complaint.setDateAdd(rs.getString("date_add"));
            complaint.setSite(rs.getInt("site"));
            complaint.setDateChange(rs.getString("date_change"));
            complaint.setUserAdd(rs.getInt("user_add"));
            complaint.setUserChange(rs.getInt("user_change"));
            complaint.setCodes(ComplaintCodeDAO.getCodesByComplaintId(rs.getInt("id")));

            // Load the drs data as well if we joined it
            try {
                complaint.setDrsAddFirst(rs.getString("drs_add_first"));
                complaint.setDrsAddLast(rs.getString("drs_add_last"));
                complaint.setDrsChgFirst(rs.getString("drs_chg_first"));
                complaint.setDrsChgLast(rs.getString("drs_chg_last"));

            } catch (SQLException e) {
                // No columns were included from drs
            }

        } catch (SQLException e) {
            e.printStackTrace();
        }

        return complaint;
    }
}
