package com.optum.pulsecheck.dao;

import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.dao.ERXDebugLogDAO;
// example:    ERXDebugLogDAO.writeLog("0", "ibex = ''");

import com.optum.pulsecheck.model.DrugOrderInfo;
import com.optum.pulsecheck.api.drfirst.model.Prescription;

public class DrugOrderDAO extends BaseDAO {
	public static final int LIMIT = 100;

	public static List<DrugOrderInfo> findRestrictedDoseUnit(int siteId, String frequency, int age, String orderId, String ndc) {
		List<DrugOrderInfo> doseUnits = new ArrayList<>();
		String sql = "EXEC pc_fdb_get_restricted_dose_unit @freq=?, @age=?, @site=?, @ndc=?";
		try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {		
			stmt.setString(1, frequency);
			stmt.setInt(2, age);
			stmt.setInt(3, siteId);
			stmt.setString(4, ndc);

			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				DrugOrderInfo info = new DrugOrderInfo();
				info.setDose(rs.getString("dose_amount"));
				info.setUnit(rs.getString("unit_id"));
				info.setUnitName(rs.getString("unit_name"));
				info.setOrderId(orderId);
				doseUnits.add(info);
			}
		} 
		catch (SQLException e) {
			e.printStackTrace();
		}
		
		if (doseUnits.size() == 0) {
			doseUnits.add(DrugOrderInfo.noneAvailable());
		}
		
		return doseUnits;
	}
	
	public static List<DrugOrderInfo> findRestrictedFrequency(int siteId, String dose, String unit, int age, String orderId, String ndc) {
		List<DrugOrderInfo> freqs = new ArrayList<>();

		//If we don't have a dose, then don't pass dose or unit
		BigDecimal doseToUse = null;
		String unitToUse = null;		
		if (dose.length() > 0) {
			doseToUse = new BigDecimal(dose);
			unitToUse = unit;
		}
		
		String sql = "EXEC pc_fdb_get_restricted_frequency @dose=?, @unit=?, @age=?, @site=?, @ndc=?";
		try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {	
			stmt.setBigDecimal(1, doseToUse);
			stmt.setString(2, unitToUse);
			stmt.setInt(3, age);
			stmt.setInt(4, siteId);
			stmt.setString(5, ndc);

			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				DrugOrderInfo info = new DrugOrderInfo();
				info.setFrequency(rs.getString("freq_id"));
				info.setFrequencyName(rs.getString("freq_name"));
				info.setOrderId(orderId);
				freqs.add(info);
			}
		} 
		catch (SQLException e) {
			e.printStackTrace();
		}
		
		if (freqs.size() == 0) {
			freqs.add(DrugOrderInfo.noneAvailable());
		}
		
		return freqs;
	}
	
	public static List<DrugOrderInfo> findRestrictedRoute(int siteId, int age, String orderId, String ndc) {	
		List<DrugOrderInfo> routes = new ArrayList<>();
		String sql = "EXEC pc_fdb_get_restricted_route @age=?, @site=?, @ndc=?";
		try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {		
			stmt.setInt(1, age);
			stmt.setInt(2, siteId);
			stmt.setString(3, ndc);

			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				DrugOrderInfo info = new DrugOrderInfo();
				info.setRoute(rs.getString("route_id"));
				info.setRouteName(rs.getString("route_name"));
				info.setOrderId(orderId);
				routes.add(info);
			}
		} 
		catch (SQLException e) {
			e.printStackTrace();
		}
		
		if (routes.size() == 0) {
			routes.add(DrugOrderInfo.noneAvailable());
		}
		
		return routes;
	}
	
	public static boolean checkOrderValidity(int siteId, String dose, String unit, int age, String orderId, String ndc, String freq, String route) {
		boolean isValid = false;
		
		BigDecimal doseToUse = null;
		// A dose that's not a number will fail 
		if (dose != null) {
			if (!dose.matches("\\d+(.\\d+)?")) {
				return false;
			}
			doseToUse = new BigDecimal(dose);
		}		
		
		String sql = "EXEC pc_fdb_restricted_order_check @age=?, @site=?, @ndc=?, @unit=?, @route=?, @freq=?, @dose=?";
		try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {		
			stmt.setInt(1, age);
			stmt.setInt(2, siteId);
			stmt.setString(3, ndc);
			stmt.setString(4, unit);
			stmt.setString(5, route);
			stmt.setString(6, freq);
			stmt.setBigDecimal(7, doseToUse);
			
			ResultSet rs = stmt.executeQuery();
			while (rs.next()) {
				isValid = rs.getString("is_valid").equals("1");
				DrugOrderInfo info = new DrugOrderInfo();
				info.setOrderId(orderId);
			}
		} 
		catch (SQLException e) {
			e.printStackTrace();
		}
		return isValid;
	}

	public static void updateOrder(String orderId, String rcopiaId, String status, String event, String token) {
		String sql = "UPDATE rx SET rcopia = ?, erx_status = ?, erx_event = ?, epcs_token = ? WHERE order_number = ?";
		try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
			stmt.setString(1, rcopiaId);
			stmt.setString(2, status);
			stmt.setString(3, event);
			stmt.setString(4, token);
			stmt.setString(5, orderId);

			ResultSet rs = stmt.executeQuery();
		} catch (SQLException e) {
			e.printStackTrace();
		}
	}

  public static void insertErrorLog(String command, String orderId, String status, String step, String message, String stackTrace) {
    String sql = "INSERT INTO rcopia_erx_error_log (command, order_number, status, step, message, stack_trace) VALUES (?,?,?,?,?,?)";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
      stmt.setString(1, command);
      stmt.setString(2, orderId);
      stmt.setString(3, status);
      stmt.setString(4, step);
      stmt.setString(5, message);
      stmt.setString(6, stackTrace);

      ResultSet rs = stmt.executeQuery();
    } catch (SQLException e) {
			e.printStackTrace();
    }
  }

  public static void rxchangeDone(String orderId) {
    String sql = "UPDATE rx SET erx_status=?, erx_notification_id=? WHERE order_number=?";
    try (Connection conn = getConnection(); PreparedStatement stmt = conn.prepareStatement(sql);) {
      stmt.setString(1, "U");
      stmt.setString(2, "");
      stmt.setString(3, orderId);

      ResultSet rs = stmt.executeQuery();
    } catch (SQLException e) {
			e.printStackTrace();
    }
  }
}

