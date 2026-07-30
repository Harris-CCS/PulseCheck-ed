package com.optum.pulsecheck.web.filters;

import java.util.ArrayList;
import java.util.List;

import java.io.IOException;

import java.security.cert.X509Certificate;
import javax.servlet.Filter;
import javax.servlet.FilterChain;
import javax.servlet.FilterConfig;
import javax.servlet.ServletException;
import javax.servlet.ServletRequest;
import javax.servlet.ServletResponse;
import javax.servlet.annotation.WebFilter;
import javax.servlet.http.*;

import com.optum.pulsecheck.dao.SessionDAO;
import com.optum.pulsecheck.model.Session;

/**
 * Servlet Filter implementation class SessionFilter
 */
@WebFilter(filterName="SessionFilter")
public class SessionFilter implements Filter {

	private static final String SESSION_COOKIE_NAME = "seedG77a";

	/**
     * Default constructor. 
     */
    public SessionFilter() {
        // TODO Auto-generated constructor stub
    }

	/**
	 * @see Filter#destroy()
	 */
	public void destroy() {
		// TODO Auto-generated method stub
	}

	/**
	 * @see Filter#doFilter(ServletRequest, ServletResponse, FilterChain)
	 */
	public void doFilter(ServletRequest request, ServletResponse response, FilterChain chain) throws IOException, ServletException {
		List<String> noSessionUrls = new ArrayList<>();
		noSessionUrls.add("/authentication/pulsecheck_credentials");
		noSessionUrls.add("/authentication/biometrics/identify");

		boolean sessionFound = false;
		X509Certificate[] certs = (X509Certificate[]) request.getAttribute("javax.servlet.request.X509Certificate");
    if (null != certs && certs.length > 0 && request.getRemoteAddr().equals("127.0.0.1")) {
    	chain.doFilter(request, response);
			return;
    }
    HttpServletRequest httpRequest = (HttpServletRequest) request;
		Cookie[] cookies = httpRequest.getCookies();
		Session session = null;
		if (cookies != null) {
			for (Cookie c : cookies) {
				if (SESSION_COOKIE_NAME.equals(c.getName())) {
					String sessionType = c.getValue().substring(0, 1);
					String sessionId = c.getValue().substring(1);
					if (Session.TYPE_USER.equals(sessionType)) {
						session = SessionDAO.getSessionById(sessionId, sessionType);
						request.setAttribute("session", session);
						sessionFound = true;
						break;
					}
				}
			}
		}
		if (sessionFound) {
			if(session.isValid(request.getRemoteAddr(), session.getSite().getSettings().getTimeout())) {
				session.updateTimestamp();
				SessionDAO.updateSessionTimestamp(session);
				chain.doFilter(request, response);
				return;
			}
			else {
				SessionDAO.deleteSession(session);
			}
		} else {
			if (noSessionUrls.contains(httpRequest.getPathInfo())) {
				chain.doFilter(request, response);
			} else {
				HttpServletResponse httpResponse = (HttpServletResponse) response;
				httpResponse.sendError(HttpServletResponse.SC_FORBIDDEN);
			}
		}
	}

	/**
	 * @see Filter#init(FilterConfig)
	 */
	public void init(FilterConfig fConfig) throws ServletException {
		// TODO Auto-generated method stub
	}

}
