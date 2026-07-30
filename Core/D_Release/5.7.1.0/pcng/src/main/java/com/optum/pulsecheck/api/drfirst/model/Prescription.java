package com.optum.pulsecheck.api.drfirst.model;

import java.util.ArrayList;
import java.util.List;

import com.optum.pulsecheck.dao.ERXDebugLogDAO;
// example:    ERXDebugLogDAO.writeLog("0", "ibex = ''");

public class Prescription extends Model {
  private String ibex;
  private String command;
  private String statusCode;
  private String xmlSent;
  private String xmlReceived;
  
  private Provider provider;
  private Supervisor supervisor;
  private Patient patient;
  private Drug drug;
  private Pharmacy pharmacy;
  private Observation observation;

  private String action;
  
  private String notificationID;
  private String changeAction;
  private String changeCode;
  private String changeNote;
  private String changeRxRefNo;
  private String baseOrderId;
  private String baseRxRcopia;
  private String rxchangeType;

  private String orderId;
  private String rcopiaId;
  private String dose;
  private String doseUnit;
  private String route;
  private String doseTiming;
  private String quantity;
  private String quantityUnit;
  private String refills;
  private String substitutionPermitted;
  private String otherNotes;
  private String patientNotes;
  private String nadean;
  private String comments;
  private String token;
  private String status;
  private String errorCode;
  private String errorText;
  private String errorStep;
  private String errorMessage;
  private String stackTrace;
  
  private static String NONE = "-- None available --";

  public Prescription() {
    provider = new Provider();
    supervisor = new Supervisor();
    patient = new Patient();
    drug = new Drug();
    pharmacy = new Pharmacy();
    observation = new Observation();
  }

  public String getIbex() {
    return ibex;
  }
  public void setIbex(String ibex) {
    this.ibex = ibex;
  }

  public String getCommand() {
    return command;
  }
  public void setCommand(String command) {
    this.command = command;
  }

  public Provider getProvider() {
    return provider;
  }

  public void setProvider(Provider provider) {
    this.provider = provider;
  }

  public Patient getPatient() {
    return patient;
  }

  public void setPatient(Patient patient) {
    this.patient = patient;
  }
  
  public Observation getObservation() {
    return observation;
  }

  public void setObservation(Observation observation) {
    this.observation = observation;
  }
  
  public Supervisor getSupervisor() {
    return supervisor;
  }

  public void setSupervisor(Supervisor supervisor) {
    this.supervisor = supervisor;
  }


  public String getNotificationID() {
    return notificationID;
  }
  public void setNotificationID(String text) {
    this.notificationID = text;
  }

  public String getAction() {
    return action;
  }
  public void setAction(String text) {
    this.action = text;
  }

  public String getChangeCode() {
    return changeCode;
  }
  public void setChangeCode(String text) {
    this.changeCode = text;
  }

  public String getChangeNote() {
    return changeNote;
  }
  public void setChangeNote(String text) {
    this.changeNote = text;
  }
  
  public String getChangeRxRefNo() {
    return changeRxRefNo;
  }
  public void setChangeRxRefNo(String text) {
    this.changeRxRefNo = text;
  }
  
  public String getBaseOrderId() {
    return baseOrderId;
  }
  public void setBaseOrderId(String id) {
    this.baseOrderId = id;
  }

  public String getBaseRxRcopia() {
    return baseRxRcopia;
  }
  public void setBaseRxRcopia(String id) {
    this.baseRxRcopia = id;
  }

  public String getRxchangeType() {
    return rxchangeType;
  }
  public void setRxchangeType(String id) {
    this.rxchangeType = id;
  }

  
  public Drug getDrug() {
    return drug;
  }

  public void setDrug(Drug drug) {
    this.drug = drug;
  }

  public Pharmacy getPharmacy() {
    return pharmacy;
  }

  public void setPharmacy(Pharmacy pharmacy) {
    this.pharmacy = pharmacy;
  }

  
  public String getOrderId() {
    return orderId;
  }
  public void setOrderId(String id) {
    this.orderId = id;
  }

  public String getRcopiaId() {
    return rcopiaId;
  }

  public void setRcopiaId(String id) {
    this.rcopiaId = id;
  }

  public String getDose() {
    return dose;
  }

  public void setDose(String dose) {
    this.dose = dose;
  }

  public String getDoseUnit() {
    return doseUnit;
  }

  public void setDoseUnit(String unit) {
    this.doseUnit = unit;
  }

  public String getRoute() {
    return route;
  }

  public void setRoute(String route) {
    this.route = route;
  }

  public String getDoseTiming() {
    return doseTiming;
  }

  public void setDoseTiming(String timing) {
    this.doseTiming = timing;
  }

  public String getQuantity() {
    return quantity;
  }

  public void setQuantity(String quantity) {
    this.quantity = quantity;
  }

  public String getQuantityUnit() {
    return quantityUnit;
  }

  public void setQuantityUnit(String unit) {
    this.quantityUnit = unit;
  }

  public String getRefills() {
    return refills;
  }

  public void setRefills(String refills) {
    this.refills = refills;
  }

  public String getSubstitutionPermitted() {
    return substitutionPermitted;
  }

  public void setSubstitutionPermitted(String permitted) {
    this.substitutionPermitted = permitted;
  }

  public String getOtherNotes() {
    return otherNotes;
  }

  public void setOtherNotes(String notes) {
    this.otherNotes = notes;
  }

  public String getPatientNotes() {
    return patientNotes;
  }

  public void setPatientNotes(String notes) {
    this.patientNotes = notes;
  }

  public String getNadean() {
    return nadean;
  }

  public void setNadean(String nadean) {
    this.nadean = nadean;
  }  

  public String getComments() {
    return comments;
  }

  public void setComments(String comments) {
    this.comments = comments;
  }

  public String getToken() {
    return token;
  }

  public void setToken(String token) {
    this.token = token;
  }

  public String getStatus() {
    return status;
  }

  public void setStatus(String status) {
    this.status = status;
  }

  public String getErrorCode() {
    return errorCode;
  }

  public void setErrorCode(String code) {
    this.errorCode = code;
  }

  public String getErrorText() {
    return errorText;
  }

  public void setErrorText(String text) {
    this.errorText = text;
  }

  public String getErrorStep() {
    return errorStep;
  }

  public void setErrorStep(String text) {
    this.errorStep = text;
  }
  
  public String getStackTrace() {
    return stackTrace;
  }

  public void setStackTrace(String text) {
    this.stackTrace = text;
  }
}