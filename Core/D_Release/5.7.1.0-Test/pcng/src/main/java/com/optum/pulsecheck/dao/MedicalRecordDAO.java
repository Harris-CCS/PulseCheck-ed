package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;

import com.optum.pulsecheck.model.MedicalRecordEntry;
import com.optum.pulsecheck.model.Site;

public class MedicalRecordDAO extends BaseDAO {

	// TODO This class only implements the most basic medical record writing. Use with caution.

	public static void writeMedicalRecordLines(List<MedicalRecordEntry> entries, String patientId, Site site) {
            try (Connection conn = getConnection()) {
                conn.setAutoCommit(false);
                try {
                    // Note that MedicalRecordEntry currently only handles sys_time, user, nct, section, part and data.
                    // If other header items are ever added to that class then the following sql statement will need to be modified.
                    String sql = "EXECUTE ibex..pc_append_line_to_chart "
                        + "@ibex=?,"
                        + "@site=?,"
                        + "@sys_time=?,"
                        + "@usr=?,"
                        + "@losecs='',"
                        + "@lvl='',"
                        + "@status='',"
                        + "@doc_id='',"
                        + "@no_link='',"
                        + "@inactive_time='',"
                        + "@inactive_user='',"
                        + "@table_xref='',"
                        + "@audio='',"
                        + "@chart_xref='',"
                        + "@user_time='',"
                        + "@nct=?,"
                        + "@section=?,"
                        + "@part=?,"
                        + "@data=?";
                    for (MedicalRecordEntry entry : entries) {
                        PreparedStatement statement = conn.prepareStatement(sql);

                        statement.setString(1, patientId);
                        statement.setInt(2, site.getId());
                        statement.setString(3, entry.getEntryDateTime());
                        statement.setInt(4, entry.getUserId());
                        statement.setInt(5, entry.getTypeNum().getTypeNum());
                        statement.setString(6, entry.getSection().getTitle());
                        statement.setString(7, entry.getSubSection().getTitle());
                        statement.setString(8, entry.getData());
    
                        statement.execute();

                    }
                    conn.commit();
                } catch (SQLException e) {
                    conn.rollback();
                    e.printStackTrace();
                }
                conn.setAutoCommit(true);
            }
            catch (Exception e) {
                e.printStackTrace();                
            }
	}
}
