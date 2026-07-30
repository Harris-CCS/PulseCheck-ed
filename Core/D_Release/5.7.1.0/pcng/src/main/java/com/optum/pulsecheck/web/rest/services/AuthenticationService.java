package com.optum.pulsecheck.web.rest.services;

import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.POST;
import javax.ws.rs.Path;
import javax.ws.rs.PathParam;
import javax.ws.rs.Consumes;
import javax.ws.rs.Produces;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.Crypto;

import com.optum.pulsecheck.dao.FingerprintDAO;
import com.optum.pulsecheck.dao.UserDAO;
import com.optum.pulsecheck.dao.SessionDAO;
import com.optum.pulsecheck.dao.SiteDAO;

import com.optum.pulsecheck.model.Fingerprint;
import com.optum.pulsecheck.model.FingerprintEnrollment;
import com.optum.pulsecheck.model.FingerprintAuthentication;
import com.optum.pulsecheck.model.PulsecheckCredentials;
import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.User;
import com.optum.pulsecheck.model.UserPermissions;

import com.optum.pulsecheck.api.biometrics.fingerprint.imageprocessing.Engine;
import com.optum.pulsecheck.api.biometrics.fingerprint.imageprocessing.FingerprintMinutiaeData;

@Path("authentication")
public class AuthenticationService {
  @POST
  @Path("/pulsecheck_credentials")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String authenticateCredentials(@Context HttpServletRequest servletRequest, PulsecheckCredentials credentials) {
    Session session = (Session) servletRequest.getAttribute("session");
    credentials.setPassword(Crypto.encryptPassword(credentials.getPassword(), credentials.getPassword()));

    User user = UserDAO.getUserByLogin(credentials.getSite(), credentials.getUsername());

    if (user != null && credentials.getPassword().equals(user.getPassword())) {
      session = SessionDAO.newSession(user.getId(), servletRequest.getRemoteAddr());
      return "{ \"status\": \"ok\", \"token\": \"" + session.getId() + "\" }";
    } else {
      return "{ \"status\": \"error\" }";
    }
  }

  @GET
  @Path("/destroy_session")
  @Produces(MediaType.APPLICATION_JSON)
  public String destroySession(@Context HttpServletRequest servletRequest) {
    Session session = (Session) servletRequest.getAttribute("session");
    SessionDAO.deleteSession(session);
    return "{ \"status\": \"ok\" }";
  }

  @POST
  @Path("/biometrics/identify")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String identifyFingerprint(@Context HttpServletRequest servletRequest, FingerprintAuthentication authentication) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = null;
    User user = null;

    Engine engine = new Engine();
    FingerprintMinutiaeData authFmd = engine.importFmd(authentication.getFmd());

    List<Fingerprint> storedPrints = FingerprintDAO.getBySite(authentication.getSite());

    if (storedPrints.size() > 0) {
      FingerprintMinutiaeData[] fmds = new FingerprintMinutiaeData[storedPrints.size()];
      for (int i = 0; i < storedPrints.size(); i++) {
        fmds[i] = engine.importFmd(storedPrints.get(i).getData());
      }

      int fmdIndex = engine.identify(authFmd, 0, fmds);
      if (fmdIndex > -1) {
        user = UserDAO.getUserById(storedPrints.get(fmdIndex).getUserId());
        if (user != null) {
          session = SessionDAO.newSession(user.getId(), servletRequest.getRemoteAddr());
          return "{ \"status\": \"ok\", \"token\": \"" + session.getId() + "\", \"userId\": " + Integer.toString(user.getId()) + " }";
        }
      }
    }

    return "{ \"status\": \"error\" }";
  }

  @POST
  @Path("/biometrics/authenticate")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String authenticateFingerprint(@Context HttpServletRequest servletRequest, FingerprintAuthentication authentication) {
    Session session = (Session) servletRequest.getAttribute("session");
    User user = session.getUser();

    Engine engine = new Engine();
    FingerprintMinutiaeData authFmd = engine.importFmd(authentication.getFmd());

    List<Fingerprint> storedPrints = FingerprintDAO.getByUser(user.getId());

    if (storedPrints.size() > 0) {
      FingerprintMinutiaeData storedFmd = engine.importFmd(storedPrints.get(0).getData());
      boolean isValid = engine.validate(authFmd, storedFmd);

      if (isValid) {
        return "{ \"status\": \"ok\", \"userId\": " + Integer.toString(user.getId()) + " }";
      } else {
        return "{ \"status\": \"error\", \"message\": \"Biometric authentication failed\" }";
      }
    }

    return "{ \"status\": \"error\" }";
  }

  @POST
  @Path("/biometrics/register")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public String registerFingerprint(@Context HttpServletRequest servletRequest, FingerprintAuthentication authentication) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();
    User user = UserDAO.getUserById(authentication.getUserId());

    if (FingerprintDAO.register(site.getId(), user.getId(), authentication.getFmd())) {
      return "{ \"status\": \"ok\" }";
    }

    return "{ \"status\": \"error\" }";
  }

}
