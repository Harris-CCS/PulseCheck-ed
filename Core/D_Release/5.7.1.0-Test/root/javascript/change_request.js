function respond(change_request_id, redirect) {
  if (typeof popup == 'undefined') {  
    loadJS('javascript/popup_iframe.js');
  }
  popup({
    "animated": true,
    "url": "ibex0e.ibx?change_request_id=" + change_request_id + "&redirect=" + redirect,
    "size": POPUP_MINIMUM,
    "padding": "0"
  });
}