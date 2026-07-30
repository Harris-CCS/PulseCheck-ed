var WEBROOT = 'http://ross-perforce:8080/';

$(document).ready(function(){

 // session_check_init();


  scroll_top_init();
  $("#scroll_to_top").click(function(){scroll_top();});

  left_nav_init();

  $(window).scroll(function(){
    scroll_top_check()
    left_nav_scroll();
  });
  $(window).resize(function(){
    left_nav_scroll();
  })


  sort_side_nav();

});




function confirm_session( box ){
  $( box ).dialog('open');
}


function extend_session ( box ) {
  $( box ).dialog('close');
  $.post(WEBROOT + 'ajax/session_tracker.ibx',{ method:'extend_session'}, function(data, status) {
       response = parse_json_data(data);

       if (response == 0) {
          alert("Network error. Session could not extend session.");
          return;
       }

       if (response.error == 'true') {
          alert(response.error_message);
          return;
       }      
  });
}




function left_nav_scroll () {
  var header_height = $("#header").height();
  var scroll_height = $(window).scrollTop();

  var left_distance = $(window).scrollLeft();
  var left_nav = $("#left_nav");

  if (left_distance > 0) {
     $(left_nav).css('left', -1 * left_distance);
  } else {
     $(left_nav).css('left', '0');
  }

  if (scroll_height > header_height) {
    $(left_nav).addClass('fixed').css({height: $(window).height()});
  } else {
    $(left_nav).removeClass('fixed').css({ height: $(window).height() - $("#header").height()});
  }

}


function left_nav_init () {
  left_nav_scroll();
  var left_nav = $("#left_nav");
  $(left_nav).css({ height: $(window).height() - $("#header").height()});
}


function parse_json_data (json) {
  try {
    return $.parseJSON(json);
  }
  catch (e){
    return 0;
  }
}




function read_cookie (name) {
  name += '=';

  var cookies = document.cookie.split(/;\s*/);

  for (var i = 0; i < cookies.length; i++) {
    var cookie = cookies[i];
    if (cookie.indexOf(name) == 0) {
      var cookie_string =  cookie.substring(name.length, cookie.length);
      var cookie_parts = cookie_string.split('&');
      var cookie_values = new Array();
      for (var j = 0; j<cookie_parts.length; j+=2) {
          cookie_values[cookie_parts[j]] = cookie_parts[j+1];
      }
      return cookie_values;
    }
  }
  return null;
}



function scroll_top_init () {
  var element = $("#scroll_to_top");
  $(element).hide();

  $(window).data('top_ready', false);

  $(element).css({ position: 'fixed', bottom : '10px', right : '10px'});

  $(element).hover(
    // Hover in
    function(){
      $(element).css({textDecoration: 'underline'});
    },

    // Hover out
    function(){
      $(element).css({textDecoration: 'none'});
    }
  );
}


function scroll_top_check () {
  var top = $("#scroll_to_top");
  if ($(window).scrollTop() > $(window).height()) {
    $(window).data('top_ready', true);
    if ($(top).css('display') == 'none') {
      $(top).fadeToggle();
    }
  }
  else {
    if ($(window).data('top_ready') == false) { return; }
    $(top).fadeToggle();
    $(window).data('top_ready', false);
  }
} 


function scroll_top () {
    $('html, body').animate({
        scrollTop: $(".breadcrumbs").offset().top,
    }, 1500);
}




function session_check () {

  if($("#session_dialog").dialog('isOpen')) {
  	return;
  }

   $.post(WEBROOT + 'ajax/session_tracker.ibx', {method:'check_expire_time'}, function(data, status){
       response = parse_json_data(data);

       if (response == 0) {
       	  alert("Network error. Session could be ending soon.");
          return;
       }

       if (response.error == 'true') {
       	  alert(response.error_message);
          if (response.session_expired == 'true') {
            window.location = WEBROOT + '/index.ibx';
          }
       	  return;
       }

       if (response.expiring_soon == 'true') {
       	  confirm_session($("#session_dialog"));
       }

   });
}

function session_check_init() {
    $("#session_dialog").dialog({
     resizeable:false,
     height: 250,
     width: 350,
     modal: true,
     buttons: { 'Yes' : function() { extend_session(this);},
                'No'  : function() { $(this).dialog('close');;} 
              }
  });
  $( "#session_dialog" ).dialog('close');

  session_check();
  var five_minutes = 300000;
  var session_interval = setInterval(session_check, five_minutes); 
}




function check_json_error ( response ) {
  if (response == 0) {
    alert( 'Network or Server error. Contact webmaster.' );
    return 1;
  }

  if (response.error == 'true') {
    alert( response.error_message );
    return 1;
  }

  return 0;
}




function sort_side_nav () {
  $("#left_nav ul li").sort(asc_sort).appendTo("#left_nav ul");

}


function asc_sort(a, b){
    return ($(b).text()) < ($(a).text()) ? 1 : -1;    
}

// decending sort
function dec_sort(a, b){
    return ($(b).text()) > ($(a).text()) ? 1 : -1;    
}

