package com.optum.pulsecheck.api.drfirst.request;

import java.io.PrintWriter;
import java.io.StringWriter;

import com.optum.pulsecheck.api.drfirst.model.Prescription;

public class RxRequest extends Request {
	private Prescription prescription;
	private Boolean rxChange;
	private Boolean rxChangeDeny;
	private Boolean refill;
	private Boolean refillDeny;

	public RxRequest(Caller caller) {
		super(caller);
		prescription = new Prescription();
	}

	private void configure() {
		logTransaction = true;

		rxChange = prescription.getAction() != null
				&& (prescription.getAction().equals("approve") || prescription.getAction().equals("rxchange_deny"));
		rxChangeDeny = rxChange && prescription.getAction().equals("rxchange_deny");

		refill = prescription.getAction() != null && (prescription.getAction().equals("refill")
				|| prescription.getAction().equals("replace") || prescription.getAction().equals("refill_deny"));
		refillDeny = refill && prescription.getAction().equals("refill_deny");

		// Reset prescription action to deny if equal to rxchange_deny or refill_deny
		if (rxChangeDeny || refillDeny) {
			prescription.setAction("deny");
		}

		boolean isControlledSubstance = prescription.getDrug().getIsControlledSubstance();

		if (refill) {
			command = (isControlledSubstance == true) ? "epcs_send_reply_to_notification" : "reply_to_notification";
			refill = true;
		} else if (rxChange) {
			command = (isControlledSubstance == true) ? "epcs_send_reply_to_rxchange" : "reply_to_rxchange";
		} else {
			command = (isControlledSubstance == true) ? "epcs_send_prescription" : "prescribe";
		}
		ibex = prescription.getIbex();
	}

	public void run() {
		String step = "start";
		String message = "";

		try {
			step = "cfg";
			prescription.setErrorStep(step);
			message = "Configure Error";
			configure();
			message = "setCommand";
			this.prescription.setCommand(command);
			step = "xml'";
			message = "setXml";
			prescription.setErrorStep(step);
			message = "Xml Error" + (refill ? " for refill" : "");
			if (refill) {
				generateRefillXML();
			} else {
				generateXML();
			}

			step = "post";
			prescription.setErrorStep(step);
			message = "e-Rx Send error";
			post();

			step = "rslt";

			prescription.setErrorStep(step);

			if (refill) {
				this.prescription.setErrorCode(getXMLNodeValue("/RCExtResponse/Response/Error/Code", response));
				this.prescription.setErrorText(getXMLNodeValue("/RCExtResponse/Response/Error/Text", response));

				this.prescription
						.setRcopiaId(getXMLNodeValue("/RCExtResponse/Response/Prescription/RcopiaID", response));

				if (prescription.getDrug().getIsControlledSubstance()) {
					this.prescription.setStatus(getXMLNodeValue("/RCExtResponse/Response/Status", response));
					this.prescription.setToken(getXMLNodeValue("/RCExtResponse/Response/EPCSToken", response));
					this.prescription.setOrderId(
							getXMLNodeValue("/RCExtResponse/Response/Prescription/PrescriberOrderNumber", response));
				}

			} else {

				this.prescription.setStatus(getXMLNodeValue("/RCExtResponse/Response/Status", response));
				this.prescription.setErrorCode(getXMLNodeValue("/RCExtResponse/Response/Error/Code", response));
				this.prescription.setErrorText(getXMLNodeValue("/RCExtResponse/Response/Error/Text", response));
				if (rxChange) {
					this.prescription
							.setNotificationID(getXMLNodeValue("/RCExtResponse/Response/NotificationID", response));
					this.prescription
							.setRcopiaId(getXMLNodeValue("/RCExtResponse/Response/Prescription/RcopiaID", response));
					this.prescription
							.setToken(getXMLNodeValue("/RCExtResponse/Response/RxChange/EPCSPrescriptionToken", response));
				} else {
					if (prescription.getDrug().getIsControlledSubstance()) {
						this.prescription
								.setRcopiaId(getXMLNodeValue("/RCExtResponse/Response/RcopiaPrescriptionID", response));
					} else {
						this.prescription.setRcopiaId(
								getXMLNodeValue("/RCExtResponse/Response/Prescription/RcopiaID", response));
					}
					this.prescription
							.setToken(getXMLNodeValue("/RCExtResponse/Response/EPCSPrescriptionToken", response));
				}
			}
		} catch (Exception e) {
			this.prescription.setStatus(step == "post" ? "R" : "X");
			this.prescription.setErrorText(message);

			StringWriter sw = new StringWriter();
			PrintWriter pw = new PrintWriter(sw);
			e.printStackTrace(pw);
			this.prescription.setStackTrace(e.getMessage() + "----" + sw.toString());
		}
	}

	private void generateXML() {
		requestXml = "";

		if (rxChange) {
			requestXml += "<RxChange>" + "<NotificationID>" + escapeXml(prescription.getNotificationID())
					+ "</NotificationID>" + "<Action>" + escapeXml(prescription.getAction()) + "</Action>"
					+ "<ResponseCode>" + escapeXml(prescription.getChangeCode()) + "</ResponseCode>" + "<ResponseNote>"
					+ escapeXml(prescription.getChangeNote()) + "</ResponseNote>";
		} else {
			requestXml += "<Action>send</Action>";
		}
		if (!rxChangeDeny) {
			requestXml += "<Prescription>";
			if (rxChange) {
				requestXml += "<RxReferenceNumber>" + escapeXml(prescription.getChangeRxRefNo())
						+ "</RxReferenceNumber>";
			}
			requestXml += "<PrescriberOrderNumber>" + escapeXml(prescription.getOrderId()) + "</PrescriberOrderNumber>"
					+ "<EligibilityCheckIDList>" + "<CheckID>" + escapeXml(prescription.getPatient().getInsurance())
					+ "</CheckID>" + "</EligibilityCheckIDList>" + "<Patient>" + "<RcopiaID>"
					+ escapeXml(prescription.getPatient().getRcopiaId()) + "</RcopiaID>" + "</Patient>" + "<Provider>"
					+ "<Username>" + escapeXml(prescription.getProvider().getUsername()) + "</Username>" + "<NADEAN>"
					+ escapeXml(prescription.getNadean()) + "</NADEAN>" + "</Provider>" + "<ProviderLocation>";

			if (prescription.getProvider().getExternalId().length() > 0) {
				requestXml += "<ProviderGroup>" + "<ExternalID>" + escapeXml(prescription.getProvider().getExternalId())
						+ "</ExternalID>" + "</ProviderGroup>";
			} else {
				requestXml += "<ProviderLocationDetails>" + "<OfficeName>"
						+ escapeXml(prescription.getProvider().getOfficeName()) + "</OfficeName>" + "<Address1>"
						+ escapeXml(prescription.getProvider().getAddress1()) + "</Address1>" + "<Address2>"
						+ escapeXml(prescription.getProvider().getAddress2()) + "</Address2>" + "<City>"
						+ escapeXml(prescription.getProvider().getCity()) + "</City>" + "<State>"
						+ escapeXml(prescription.getProvider().getState()) + "</State>" + "<Zip>"
						+ escapeXml(prescription.getProvider().getZip()) + "</Zip>" + "<Phone>"
						+ escapeXml(prescription.getProvider().getPhone()) + "</Phone>" + "<Fax>"
						+ escapeXml(prescription.getProvider().getFax()) + "</Fax>" + "</ProviderLocationDetails>";
			}

			requestXml += "</ProviderLocation>";

			requestXml += getSupervisorXml();

			requestXml += "<Pharmacy>" + "<RcopiaID>" + escapeXml(prescription.getPharmacy().getRcopiaId())
					+ "</RcopiaID>" + "</Pharmacy>" + "<Sig>" + "<Drug>";

			requestXml += (prescription.getDrug().getRcopiaId().length() > 0)
					? "<RcopiaID>" + escapeXml(prescription.getDrug().getRcopiaId()) + "</RcopiaID>"
					: "<NDCID>" + escapeXml(prescription.getDrug().getNdc()) + "</NDCID>";

			requestXml += "<BrandName>" + escapeXml(prescription.getDrug().getBrandName()) + "</BrandName>" + "<Form>"
					+ escapeXml(prescription.getDrug().getForm()) + "</Form>" + "<Strength>"
					+ escapeXml(prescription.getDrug().getStrength()) + "</Strength>" + "<DrugDescription>"
					+ escapeXml(prescription.getDrug().getDrugDescription()) + "</DrugDescription>" + "</Drug>"
					+ "<Dose>" + escapeXml(prescription.getDose()) + "</Dose>" + "<DoseUnit>"
					+ escapeXml(prescription.getDoseUnit()) + "</DoseUnit>" + "<Route>"
					+ escapeXml(prescription.getRoute()) + "</Route>" + "<DoseTiming>"
					+ escapeXml(prescription.getDoseTiming()) + "</DoseTiming>" + "<Quantity>"
					+ escapeXml(prescription.getQuantity()) + "</Quantity>" + "<QuantityUnit>"
					+ escapeXml(prescription.getQuantityUnit()) + "</QuantityUnit>" + "<Refills>"
					+ escapeXml(prescription.getRefills()) + "</Refills>" + "<SubstitutionPermitted>"
					+ escapeXml(prescription.getSubstitutionPermitted()) + "</SubstitutionPermitted>" + "<OtherNotes>"
					+ escapeXml(prescription.getOtherNotes()) + "</OtherNotes>" + "<PatientNotes>"
					+ escapeXml(prescription.getPatientNotes()) + "</PatientNotes>" + "<Comments>"
					+ escapeXml(prescription.getComments()) + "</Comments>" + "</Sig>";

			requestXml += getPatientObservationXml();

			requestXml += "</Prescription>";
		}

		if (rxChange) {
			requestXml += "</RxChange>";
		}
	}

	private void generateRefillXML() {

		//requestXml = "<NotificationList>" + "<Notification>" + "<RcopiaID>"
		//		+ escapeXml(prescription.getNotificationID()) + "</RcopiaID>";

		requestXml = "<Notification>" + "<RcopiaID>"
				+ escapeXml(prescription.getNotificationID()) + "</RcopiaID>";

		if (!refillDeny) {
			requestXml += "<PrescriberOrderNumber>" + escapeXml(prescription.getOrderId()) + "</PrescriberOrderNumber>"
					+ "<EligibilityCheckIDList>" + "<CheckID>" + escapeXml(prescription.getPatient().getInsurance())
					+ "</CheckID>" + "</EligibilityCheckIDList>";
		}

		requestXml += getProviderXml();

		if (prescription.getAction().equals("replace")) {
			requestXml += getPrescriptionXml();
		}

		requestXml += "<Action>" + escapeXml(prescription.getAction()) + "</Action>";

		if (rxChangeDeny || refillDeny) {
			requestXml += "<DenialCode>" + escapeXml(prescription.getChangeCode()) + "</DenialCode>";
		}

		//requestXml += "</Notification></NotificationList>";
		requestXml += "</Notification>";

	}

	public String getPrescriptionXml() {

		String prescriptionXml = "<Prescription>" + "<PrescriberOrderNumber>" + escapeXml(prescription.getOrderId())
				+ "</PrescriberOrderNumber>" + "<EligibilityCheckIDList>" + "<CheckID>"
				+ escapeXml(prescription.getPatient().getInsurance()) + "</CheckID>" + "</EligibilityCheckIDList>"
				+ "<RxReferenceNumber>" + escapeXml(prescription.getChangeRxRefNo()) + "</RxReferenceNumber>"
				+ "<Patient>" + "<RcopiaID>" + escapeXml(prescription.getPatient().getRcopiaId()) + "</RcopiaID>"
				+ "</Patient>";

		prescriptionXml += getProviderXml();
		prescriptionXml += getProviderLocationXml();
		prescriptionXml += getSupervisorXml();
		prescriptionXml += getPharmacyXml();
		prescriptionXml += getSigXml();
		prescriptionXml += getPatientObservationXml();
		prescriptionXml += "</Prescription>";

		return prescriptionXml;
	}

	public String getPatientObservationXml() {
		String obsDate = prescription.getIbex();

		String patientObservationXml = "<PatientObservation>" +
			"<WeightKg>" + escapeXml(prescription.getObservation().getWeight()) + "</WeightKg>" +
			"<HeightCm>" + escapeXml(prescription.getObservation().getHeight()) + "</HeightCm>" +
			"<ObservationDate>" + obsDate.substring(4,6) + "/" + obsDate.substring(6,8) + "/" + obsDate.substring(0,4) + "</ObservationDate>" +
		"</PatientObservation>";

		return patientObservationXml;
	}

	public String getPharmacyXml() {

		String pharmacyXml = "<Pharmacy>" + "<RcopiaID>" + escapeXml(prescription.getPharmacy().getRcopiaId())
				+ "</RcopiaID>" + "</Pharmacy>";

		return pharmacyXml;
	}

	public String getProviderLocationXml() {

		String providerLocationXml = "<ProviderLocation>";

		if (prescription.getProvider().getExternalId().length() > 0) {
			providerLocationXml += "<ProviderGroup>" + "<ExternalID>"
					+ escapeXml(prescription.getProvider().getExternalId()) + "</ExternalID>" + "</ProviderGroup>";
		}

		providerLocationXml += "</ProviderLocation>";

		return providerLocationXml;

	}

	public String getProviderXml() {

		String providerXml = "<Provider>" + "<Username>" + escapeXml(prescription.getProvider().getUsername())
				+ "</Username>";

		if (prescription.getProvider().getExternalId().length() > 0) {
			providerXml += "<ExternalID>" + escapeXml(prescription.getProvider().getExternalId()) + "</ExternalID>";
		}

		if (prescription.getDrug().getIsControlledSubstance()) {
			providerXml += "<NADEAN>" + escapeXml(prescription.getNadean()) + "</NADEAN>";
		}

		providerXml += "</Provider>";

		return providerXml;
	}

	public String getSigXml() {

		String sigXml = "<Sig>" + "<Drug>" + "<RcopiaID>" + escapeXml(prescription.getDrug().getRcopiaId())
				+ "</RcopiaID>" + "<DrugDescription>" + escapeXml(prescription.getDrug().getDrugDescription())
				+ "</DrugDescription>" + "<BrandName>" + escapeXml(prescription.getDrug().getBrandName())
				+ "</BrandName>" + "<Form>" + escapeXml(prescription.getDrug().getForm()) + "</Form>" + "<Strength>"
				+ escapeXml(prescription.getDrug().getStrength()) + "</Strength>" + "</Drug>" + "<Dose>"
				+ escapeXml(prescription.getDose()) + "</Dose>" + "<DoseUnit>" + escapeXml(prescription.getDoseUnit())
				+ "</DoseUnit>" + "<Route>" + escapeXml(prescription.getRoute()) + "</Route>" + "<DoseTiming>"
				+ escapeXml(prescription.getDoseTiming()) + "</DoseTiming>" + "<Quantity>"
				+ escapeXml(prescription.getQuantity()) + "</Quantity>" + "<QuantityUnit>"
				+ escapeXml(prescription.getQuantityUnit()) + "</QuantityUnit>" + "<Refills>"
				+ escapeXml(prescription.getRefills()) + "</Refills>" + "<SubstitutionPermitted>"
				+ escapeXml(prescription.getSubstitutionPermitted()) + "</SubstitutionPermitted>" + "<OtherNotes>"
				+ escapeXml(prescription.getOtherNotes()) + "</OtherNotes>" + "<PatientNotes>"
				+ escapeXml(prescription.getPatientNotes()) + "</PatientNotes>" + "<Comments>"
				+ escapeXml(prescription.getComments()) + "</Comments>" + "</Sig>";

		return sigXml;
	}

	public String getSupervisorXml() {

		String supervisorXml = "";

		if (prescription.getSupervisor().getNpi().length() > 0) {
			supervisorXml += "<Supervisor>" + "<Username>" + escapeXml(prescription.getSupervisor().getUsername())
					+ "</Username>" + "<FirstName>" + escapeXml(prescription.getSupervisor().getFirstName())
					+ "</FirstName>" + "<LastName>" + escapeXml(prescription.getSupervisor().getLastName())
					+ "</LastName>" + "<Dea>" + escapeXml(prescription.getSupervisor().getDea()) + "</Dea>" + "<Npi>"
					+ escapeXml(prescription.getSupervisor().getNpi()) + "</Npi>" + "<Address1>"
					+ escapeXml(prescription.getSupervisor().getAddress1()) + "</Address1>" + "<Address2>"
					+ escapeXml(prescription.getSupervisor().getAddress2()) + "</Address2>" + "<City>"
					+ escapeXml(prescription.getSupervisor().getCity()) + "</City>" + "<State>"
					+ escapeXml(prescription.getSupervisor().getState()) + "</State>" + "<Zip>"
					+ escapeXml(prescription.getSupervisor().getZip()) + "</Zip>" + "<Phone>"
					+ escapeXml(prescription.getSupervisor().getPhone()) + "</Phone>" + "<Fax>"
					+ escapeXml(prescription.getSupervisor().getFax()) + "</Fax>" + "</Supervisor>";
		}

		return supervisorXml;
	}

	public Prescription getPrescription() {
		return prescription;
	}

	public void setPrescription(Prescription prescription) {
		this.prescription = prescription;
	}
}
