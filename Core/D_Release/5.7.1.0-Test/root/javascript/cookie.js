// This file contains methods that can Save, Get and Delete session cookies
//
// Objects:
//   N/A
//
// Purpose:
//   Allow temporary storage of session cookies 
//
// Methods:
//   setCookie
//   getCookie
//   deleteCookie
//


// Method:
//   setCookie
// Parameters:
//   1) name of the cookie
//   2) value to be saved
// Returns:
//   n/a
function setCookie( name, value ) {
  document.cookie = name + "=" + escape( value );
}


// Method:
//   getCookie
// Parameters:
//   1) name of the cookie to find
// Returns:
//   n/a
function getCookie( find_name ) {
  var a_all_cookies = document.cookie.split( ';' );
  var a_temp_cookie = '';
  var cookie_name = '';
  var cookie_value = '';
  var b_cookie_found = false; // set boolean t/f default f
  for ( i = 0; i < a_all_cookies.length; i++ ) {
    a_temp_cookie = a_all_cookies[i].split( '=' );
    cookie_name = a_temp_cookie[0].replace(/^\s+|\s+$/g, '');
    if ( cookie_name == find_name ) {
      b_cookie_found = true;
      if ( a_temp_cookie.length > 1 ) {
        cookie_value = unescape( a_temp_cookie[1].replace(/^\s+|\s+$/g, '') );
      }
      return cookie_value;
      break;
    }
    a_temp_cookie = null;
    cookie_name = '';
  }
  if ( !b_cookie_found ) {
    return null;
  }
}


// Method:
//   deleteCookie
// Parameters:
//   1) name of the cookie to delete
// Returns:
//   n/a
function deleteCookie( name ) {
  if ( getCookie( name ) ) document.cookie = name + "=" + ";expires=Thu, 01-Jan-1970 00:00:01 GMT";
}
