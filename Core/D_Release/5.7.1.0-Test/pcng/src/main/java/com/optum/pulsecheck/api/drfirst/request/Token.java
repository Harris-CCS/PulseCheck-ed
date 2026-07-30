package com.optum.pulsecheck.api.drfirst.request;

import java.util.Date;

public class Token {
  private String token;
  private Date date;

  public Token(String token, Date date) {
    this.token = token;
    this.date = date;
  }

  public String getToken() {
    return token;
  }

  public void setToken(String token) {
    this.token = token;
  }

  public Date getDate() {
    return date;
  }

  public void setDate(Date date) {
    this.date = date;
  }
}