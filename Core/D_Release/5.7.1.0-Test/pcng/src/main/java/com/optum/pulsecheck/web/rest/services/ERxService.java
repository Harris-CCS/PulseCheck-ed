package com.optum.pulsecheck.web.rest.services;

import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.POST;
import javax.ws.rs.Path;
import javax.ws.rs.Consumes;
import javax.ws.rs.Produces;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.api.drfirst.ErxCancel;
import com.optum.pulsecheck.api.drfirst.ErxDelete;
import com.optum.pulsecheck.api.drfirst.ErxChange;
import com.optum.pulsecheck.api.drfirst.ErxFill;
import com.optum.pulsecheck.api.drfirst.ErxNewToken;
import com.optum.pulsecheck.api.drfirst.EPCSStateDrug;
import com.optum.pulsecheck.api.drfirst.LAC;
import com.optum.pulsecheck.api.drfirst.Rx;

import com.optum.pulsecheck.api.drfirst.model.LACGrantor;
import com.optum.pulsecheck.api.drfirst.model.Prescription;
import com.optum.pulsecheck.api.drfirst.request.Caller;

import com.optum.pulsecheck.dao.ERXDebugLogDAO;
// example:    ERXDebugLogDAO.writeLog("0", "ibex = ''");

import com.optum.pulsecheck.dao.ErxCancelDAO;
import com.optum.pulsecheck.dao.ErxDeleteDAO;
import com.optum.pulsecheck.dao.ErxNewTokenDAO;
import com.optum.pulsecheck.dao.ErxUpdateEventDAO;
import com.optum.pulsecheck.dao.UserDAO;
import com.optum.pulsecheck.dao.DrugOrderDAO;
import com.optum.pulsecheck.dao.LACAuditLogDAO;

import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;
import com.optum.pulsecheck.model.LACAuditEntry;

import com.optum.pulsecheck.web.rest.presentation.EPCSStateDrugInfo;
import com.optum.pulsecheck.web.rest.presentation.ErxCancelInfo;
import com.optum.pulsecheck.web.rest.presentation.ErxDeleteInfo;
import com.optum.pulsecheck.web.rest.presentation.ErxChangeInfo;
import com.optum.pulsecheck.web.rest.presentation.ErxFillInfo;
import com.optum.pulsecheck.web.rest.presentation.ErxNewTokenInfo;
import com.optum.pulsecheck.web.rest.presentation.ErxRefillInfo;
import com.optum.pulsecheck.web.rest.presentation.LogicalAccessControlInfo;
import com.optum.pulsecheck.web.rest.presentation.ProcessedRx;
import com.optum.pulsecheck.web.rest.presentation.ProcessedRxList;
import com.optum.pulsecheck.web.rest.presentation.RxList;


@Path("erx")
public class ERxService {

  @POST
  @Path("/lac")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public LogicalAccessControlInfo lac(@Context HttpServletRequest servletRequest, LogicalAccessControlInfo lacInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();
    User user = session.getUser();
    User provider = UserDAO.getUserById(lacInfo.getStaffNum());

    if (!hasLacPermission(user, provider)) {
      lacInfo.setErrorCode("NO_LAC_PERM");
      lacInfo.setErrorText("You do not have permission for LAC.");
    } else {
      // Log the LAC attempt
      LACAuditEntry auditEntry = new LACAuditEntry();
      auditEntry.setUser(user);
      auditEntry.setSite(site.getId());
      auditEntry.setStaffNum(lacInfo.getStaffNum());
      auditEntry.setValidatingNpi(lacInfo.getValidatingNpi());
      auditEntry.setRcopiaUsername(lacInfo.getProviders().get(0).getUsername());
      LACAuditLogDAO.writeLog(auditEntry);

      // Send the LAC request and get the token back
      LAC lac = new LAC(getCaller(site,2));
      lac.setGrantor(new LACGrantor(user.getFirstName(), user.getLastName(), String.valueOf(user.getId())));
      lac.setValidatingPrescriberNpi(lacInfo.getValidatingNpi());
      lac.setProviders(lacInfo.getProviders());
      lac.submit();

      // Prepare the return object containing the LAC info
      lacInfo.setToken(lac.getToken());
      lacInfo.setErrorCode(lac.getErrorCode());
      lacInfo.setErrorText(lac.getErrorText());
    }

    return lacInfo;
  }

  @POST
  @Path("/cancel")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String cancel(@Context HttpServletRequest servletRequest, ErxCancelInfo cancelInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    ErxCancel erxCancel = new ErxCancel(getCaller(site,3), cancelInfo);
    erxCancel.submit();
    ERXDebugLogDAO.writeLog("0", "cancel = '" + erxCancel.getStatus() + "'");

    if (erxCancel.getStatus().equals("ok")) {
      ErxCancelDAO.updateOrder(cancelInfo.getOrderNumber(), cancelInfo.getRcopiaId(), erxCancel.getEventCode(), erxCancel.getCancelStatus());
    }
    else {
      ErxCancelDAO.failOrder(cancelInfo.getOrderNumber(), cancelInfo.getRcopiaId(), erxCancel.getEventCode(), erxCancel.getEventText());
    }
    return erxCancel.getResponse();
  }

  @POST
  @Path("/delete")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String delete(@Context HttpServletRequest servletRequest, ErxDeleteInfo deleteInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    ErxDelete erxDelete = new ErxDelete(getCaller(site,3), deleteInfo);
    erxDelete.submit();
    if (erxDelete.getStatus().equals("ok")) {
      ErxDeleteDAO.updateOrder(deleteInfo.getOrderNumber(), deleteInfo.getRcopiaId(), erxDelete.getEventCode(), erxDelete.getDeleteAction(), erxDelete.getEventText());
    }
    else {
      ErxDeleteDAO.failOrder(deleteInfo.getOrderNumber(), deleteInfo.getRcopiaId(), erxDelete.getEventCode(), erxDelete.getErrorText());
    }
    return erxDelete.getResponse();
  }

  @POST
  @Path("/change")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String change(@Context HttpServletRequest servletRequest, ErxChangeInfo changeInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    ErxChange erxChange = new ErxChange(getCaller(site,2), changeInfo);
    erxChange.submit();
    return erxChange.getResponse();
  }

  @POST
  @Path("/fill")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String fill(@Context HttpServletRequest servletRequest, ErxFillInfo fillInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    ErxFill erxFill = new ErxFill(getCaller(site,2), fillInfo);
    erxFill.submit();
    return erxFill.getResponse();
  }

  @POST
  @Path("/new_token")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String new_token(@Context HttpServletRequest servletRequest, ErxNewTokenInfo newTokenInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    ErxNewToken erxNewToken = new ErxNewToken(getCaller(site,3), newTokenInfo.getOldToken());
    erxNewToken.submit();
    String newToken = erxNewToken.getNewToken();
    String reason = "";
    if (erxNewToken.getStatus().equals("ok")) {
      if (newToken.length() > 0) {
        reason = "Token - old(" + newTokenInfo.getOldToken() + "), new(" + newToken + ")";
      }
      ErxNewTokenDAO.updateOrder(newTokenInfo.getOrderNumber(), newTokenInfo.getRcopiaId(), erxNewToken.getEventCode(), erxNewToken.getEventText(), reason, newToken);
    }
    else {
      ErxNewTokenDAO.failOrder(newTokenInfo.getOrderNumber(), newTokenInfo.getRcopiaId(), erxNewToken.getEventCode(), erxNewToken.getErrorText());
    }
    return erxNewToken.getResponse();
  }

  /*
   *    Supports the following commands;
   *        prescribe
   *        epcs_send_prescription
   *        reply_to_rxchange
   *        epcs_reply_to_rxchange
   */
	@POST
	@Path("/send")
	@Consumes(MediaType.APPLICATION_JSON)
	@Produces(MediaType.APPLICATION_JSON)
	public List<ProcessedRx> send(@Context HttpServletRequest servletRequest, RxList prescriptions) {
		Session session = (Session) servletRequest.getAttribute("session");
		Site site = session.getSite();
   // Send requests for async processing and wait for all responses to return.
    Rx rx = new Rx(getCaller(site,3));
    rx.setPrescriptions(prescriptions.getPrescriptions());
    rx.submit();

    // Update the prescriptions in PulseCheck with the responses from Dr. First.
    for (Prescription prescription : prescriptions.getPrescriptions()) {
      String command =  prescription.getCommand();
      String status = prescription.getStatus();
      String orderId = prescription.getOrderId();
      String baseOrderId = prescription.getBaseOrderId();
      String rcopiaId = prescription.getRcopiaId();
      String baseRxRcopia = prescription.getBaseRxRcopia();
      String rxchangeType = prescription.getRxchangeType();
      String action = prescription.getAction();

      if (status.equals("ok")) {
        String erxStatus = "S";
        String erxEvent = "Submitted";
        String erxToken = "";
        if (! ("").equals(prescription.getToken())) {
          erxStatus = "A";
          erxToken = prescription.getToken();
          erxEvent += " for EPCS Authentication";
        }
        if (action.equals("")) {
          DrugOrderDAO.updateOrder(orderId, rcopiaId, erxStatus, erxEvent, erxToken);
        }
        else {
          if (action.equals("deny")) {
            DrugOrderDAO.rxchangeDone(baseOrderId);
            ErxUpdateEventDAO.addEvent(baseRxRcopia, "PCrcds", "e-Rx Change Request - Deny sent", prescription.getChangeCode() + ":" + prescription.getChangeNote());
          }
          else if (rxchangeType.equals("P")) {
            DrugOrderDAO.rxchangeDone(baseOrderId);
            ErxUpdateEventDAO.addEvent(baseRxRcopia, "PCrcas", "e-Rx Request - Prior Auth info sent", prescription.getChangeCode() + ":" + prescription.getChangeNote());
          }
          else {
            DrugOrderDAO.updateOrder(baseOrderId, baseRxRcopia, "U", "Changed", "");
            DrugOrderDAO.updateOrder(orderId, rcopiaId, erxStatus, erxEvent, erxToken);
            ErxUpdateEventDAO.addEvent(rcopiaId, "PCrcas", "e-Rx Change Request - Accept sent", baseOrderId + ":" + prescription.getDrug().getDrugDescription());
          }
        }
      }
      else if (status.equals("error")) {
        String erxStatus = "E";
        String erxEvent = prescription.getErrorText();
        DrugOrderDAO.insertErrorLog(command, orderId, erxStatus, prescription.getErrorStep(), erxEvent, "");
        if (action.equals("")) {
          DrugOrderDAO.updateOrder(orderId, rcopiaId, erxStatus, erxEvent, "");
        }
        else {
          if (prescription.getErrorCode().equals("duplicate_request_id")) {
            DrugOrderDAO.rxchangeDone(orderId);
          }
          if (action.equals("deny")) {
            ErxUpdateEventDAO.addEvent(baseRxRcopia, "PCrcdf", "e-Rx Change Request - Deny failed", prescription.getChangeCode() + ":" + prescription.getChangeNote());
          }
          else if (rxchangeType.equals("P")) {
            ErxUpdateEventDAO.addEvent(baseRxRcopia, "PCrcaf", "e-Rx Change Request - Prior Auth info failed", prescription.getChangeCode() + ":" + prescription.getChangeNote());
          }
          else {
            DrugOrderDAO.updateOrder(orderId, rcopiaId, erxStatus, erxEvent, "");
            DrugOrderDAO.updateOrder(baseOrderId, baseRxRcopia, erxStatus, erxEvent, "");
            ErxUpdateEventDAO.addEvent(baseRxRcopia, "PCrcaf", "e-Rx Change Request - Accept failed", baseOrderId + ":" + prescription.getDrug().getDrugDescription());
          }
        }
      }
      else { // an unknown error trapped by a 'catch'
        String erxStatus = "F";
        String erxEvent = prescription.getErrorText();
        if (action.equals("")) {
          DrugOrderDAO.insertErrorLog(command, orderId, erxStatus, prescription.getErrorStep(), erxEvent, prescription.getStackTrace());
          DrugOrderDAO.updateOrder(orderId, rcopiaId, erxStatus, erxEvent, "");
        }
        else {
          DrugOrderDAO.insertErrorLog(command, baseOrderId, erxStatus, prescription.getErrorStep(), erxEvent, prescription.getStackTrace());
          DrugOrderDAO.updateOrder(baseOrderId, baseRxRcopia, erxStatus, erxEvent, "");
        }
      }
    }

    // Initialize and return the response object. This is so we can send back only the info we need instead of all the details of the prescription, which aren't necessary.
    ProcessedRxList processedRxList = new ProcessedRxList(prescriptions);
		return processedRxList.getPrescriptions();
	}

  @POST
  @Path("/check-epcs-state-drug-permission")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String checkEpcsStateDrugPermission(@Context HttpServletRequest servletRequest, EPCSStateDrugInfo stateDrugInfo) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    // Send requests for async processing and wait for all responses to return.
    EPCSStateDrug stateDrug = new EPCSStateDrug(getCaller(site,1), site);

    stateDrug.setNdcs(stateDrugInfo.getNdcs());
    stateDrug.setProviderState(stateDrugInfo.getProviderState());
    stateDrug.setPharmacy(stateDrugInfo.getPharmacy());
    stateDrug.submit();

    return stateDrug.getPermissions();
  }

  // Determine if user has LAC permission.
  // The provider must have e-Rx write permission.
  // The admin user (grantor) must have write permission to the role of the provider.
  private Boolean hasLacPermission(User user, User provider) {
    Boolean hasPermission = false;

    if (provider.getPermissions().getPermission(UserPermissions.ERX).equalsIgnoreCase("W")) {
      if (provider.getType().equalsIgnoreCase(User.TYPE_PHYSICIAN) && user.getPermissions().getPermission(UserPermissions.DOCTORS).equalsIgnoreCase("W")) {
        hasPermission = true;
      } else if (provider.getType().equalsIgnoreCase(User.TYPE_NURSE) && user.getPermissions().getPermission(UserPermissions.NURSES).equalsIgnoreCase("W")) {
        hasPermission = true;
      } else if (provider.getType().equalsIgnoreCase(User.TYPE_ASSOCIATE) && user.getPermissions().getPermission(UserPermissions.ASSOCIATES).equalsIgnoreCase("W")) {
        hasPermission = true;
      } else if (provider.getType().equalsIgnoreCase(User.TYPE_ADMINISTRATOR) && user.getPermissions().getPermission(UserPermissions.ADMINISTRATORS).equalsIgnoreCase("W")) {
        hasPermission = true;
      } else if (provider.getType().equalsIgnoreCase(User.TYPE_ORDERING_PHYSICIAN) && user.getPermissions().getPermission(UserPermissions.ORDERS).equalsIgnoreCase("W")) {
        hasPermission = true;
      }
    }

    return hasPermission;
  }

  private Caller getCaller(Site site, Integer url) {
    Caller caller = new Caller();
    caller.setUrl(url == 1 ? site.getErxUrl() : (url == 2 ? site.getErxUploadUrl() : site.getErxEngineUrl()));
    caller.setApiVersion(site.getErxApiVersion());
    caller.setApplication(site.getErxApplicationName());
    caller.setPracticeName(site.getErxPracticeName());
    caller.setPracticeUsername(site.getErxPracticeUsername());
    caller.setVendorName(site.getErxVendorName());
    caller.setVendorPassword(site.getErxVendorPassword());
    caller.setStation(site.getErxStation());
    return caller;
  }

}
