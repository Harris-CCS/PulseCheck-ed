package net;
import io.Logger;

import java.io.IOException;

import org.apache.http.HttpEntity;
import org.apache.http.HttpResponse;
import org.apache.http.ParseException;
import org.apache.http.client.CookieStore;
import org.apache.http.client.HttpClient;
import org.apache.http.client.config.CookieSpecs;
import org.apache.http.client.config.RequestConfig;
import org.apache.http.client.methods.HttpPost;
import org.apache.http.cookie.ClientCookie;
import org.apache.http.entity.mime.HttpMultipartMode;
import org.apache.http.entity.mime.MultipartEntityBuilder;
import org.apache.http.impl.client.BasicCookieStore;
import org.apache.http.impl.client.HttpClientBuilder;
import org.apache.http.impl.cookie.BasicClientCookie;
import org.apache.http.util.EntityUtils;

import exceptions.PulsecheckException;
import presentation.DefaultView;


/**
 * Uploader class to handle uploading images and other payloads through POST
 * Uploading should only be done via POST, not GET.
 * 
 * @author Zsyed
 */
public class Uploader implements Runnable {
	
	/** The request url to POST to. */
	private String request = "";
	
	/** The client. */
	private HttpClient client;
	
	/** The cookie store. */
	private CookieStore cookieStore;
	
	/** The global config. */
	private RequestConfig globalConfig;
	
	/** The form. */
	private MultipartEntityBuilder form;
	
	/** The post. */
	private HttpPost post;
	
	private Logger logger;
	
	private DefaultView parent;
	
	private int requestId;
	
	/**
	 * Instantiates a new uploader.
	 *
	 * @param request the request url
	 */
	public Uploader(String request, int requestId) {
		this.request = request;
		this.requestId = requestId;
		
		logger = Logger.instance();
		
		this.post = new HttpPost(this.request);
		this.form = MultipartEntityBuilder.create();
		this.form.setMode(HttpMultipartMode.BROWSER_COMPATIBLE);
		
		// Create A Cookie Policy
		this.globalConfig = RequestConfig.custom().setCookieSpec(CookieSpecs.BEST_MATCH).build();
		this.cookieStore = new BasicCookieStore();
	}
	
	
	public void setParent(DefaultView parent) {
		this.parent = parent;
	}
	
	
	/**
	 * Adds the cookie to the payload.
	 *
	 * @param key the key
	 * @param value the value
	 * @param domain the domain
	 */
	public void addCookie (String key, String value, String domain) {
		BasicClientCookie cookie = new BasicClientCookie(key, value);
		cookie.setVersion(0);
		cookie.setDomain(domain);
		cookie.setPath("/");
		cookie.setAttribute(ClientCookie.VERSION_ATTR, "1");
		cookie.setAttribute(ClientCookie.DOMAIN_ATTR, domain);
		cookieStore.addCookie(cookie);
	}
	
	
	/**
	 * Creates the client for connecting to the server
	 */
	public void createClient () {
		this.client = HttpClientBuilder.create().setDefaultRequestConfig(globalConfig).setDefaultCookieStore(cookieStore).build();
	}
	
	
	/**
	 * Adds the parameter in the POST body
	 *
	 * @param key the key
	 * @param value the value
	 */
	public void addParam(String key, String value) {
		form.addTextBody(key, value);
	}
	
	
	/**
	 * Adds the parameter in the POST body
	 *
	 * @param key the key
	 * @param value the value
	 */
	public void addParam(String key, int value) {
		form.addTextBody(key, String.valueOf(value));
	}
	
	/**
	 * Adds the binary parameter in the POST body
	 *
	 * @param key the key
	 * @param binary the binary
	 */
	public void addBinaryParam(String key, byte[] binary) {
		form.addBinaryBody(key, binary);
	}
	
	
	/**
	 * Upload payload to the server via POST
	 */
	public void upload () {
		parent.addImageAcquired();
		HttpEntity entity = form.build();
		createClient();
		post.setEntity(entity);
		boolean error = false;
		try {
			parent.increaseJobCount();
			logger.print("Sending upload to " + post.getURI().toASCIIString());
			HttpResponse response = client.execute(post);
			// Error returned in http response
			if (response.getStatusLine().getStatusCode() != 200) {
				logger.log("HTTP Response " + response.getStatusLine().getStatusCode());
				logger.debug(response.getStatusLine().getReasonPhrase());
				throw new PulsecheckException(PulsecheckException.UPLOAD_ERROR);
			}
			String responseString = EntityUtils.toString(response.getEntity(), "UTF-8");
			parent.processUploadResult(responseString, this.requestId);
		} catch (IOException e) {
			// Error in connecting to the web server to upload payload
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			error = true;
		} catch (ParseException e) {
			logger.logStackTrace(e.getStackTrace(), e.getMessage());
			logger.log("Parsing error on upload response");
			error = true;
		} catch (PulsecheckException e) { 
			logger.debug("Got a bad response from ibex9w");
			logger.logErrorCode(e.getErrorCode());
			parent.setErrorState(true);
			error = true;
		} finally {
			if (error) {
				parent.uploadError(this.requestId);
			}
		}
	}
	
	
	@Override
	public void run() {
		logger.print("Uploading in new thread");
		upload();
		parent.decreaseJobCount();
	}
	
}
