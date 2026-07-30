package com.optum.pulsecheck.web.rest.services;

import java.util.ArrayList;
import java.util.List;

import javax.servlet.http.HttpServletRequest;
import javax.ws.rs.GET;
import javax.ws.rs.POST;
import javax.ws.rs.Path;
import javax.ws.rs.Consumes;
import javax.ws.rs.Produces;
import javax.ws.rs.core.Context;
import javax.ws.rs.core.MediaType;

import com.optum.pulsecheck.model.Session;
import com.optum.pulsecheck.model.Site;

@Path("configuration")
public class ConfigurationService {
  @GET
  @Path("/site")
  @Consumes(MediaType.APPLICATION_JSON)
  @Produces(MediaType.APPLICATION_JSON)
  public Site getSite(@Context HttpServletRequest servletRequest) {
    Session session = (Session) servletRequest.getAttribute("session");
    Site site = session.getSite();

    return site;
  }
}