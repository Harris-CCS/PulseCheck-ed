
$(document).ready(function(){

  init_password();

});


function init_password () {
	var prompt = $("#password_prompt");
	$(prompt).hide();
	$(prompt).dialog({
		 autoOpen: false,
     height:  350,
     width:   350,
     modal:   true,
     closeOnEscape: false,
     open : function(){
               $(".ui-dialog-titlebar-close", $(this).parent()).hide();
            },
     buttons: {
     	 'Confirm' : function(){
                       var pw = $("#password").val();
                       $.post(WEBROOT + 'ajax/admin.ibx', {method: 'save_password', password:pw}, function(data, textStatus, xhr) {

                         if(data == 'error') {
                         	  alert('Invalid password');
                         	  return;
                         }
                         
                         $(prompt).dialog('close');
                       });
     	             }
     }
	});

  var five_minutes = 300000;
  var password_interval = setInterval(check_password, five_minutes); 

  check_password();

}




function check_password () {
	var prompt = $("#password_prompt");
	var cookie = read_cookie( 'ADMIN_ACCOUNT' );
	if (cookie == null) {
     $(prompt).dialog('open');
	}

  $.post(WEBROOT + 'ajax/admin.ibx', { method:'check_password_expire'}, function(data, textStatus, xhr) {
  	var response = parse_json_data( data );

  	if (check_json_error(response)) {
       $(prompt).dialog('open');
       return;
  	}

  	if (response.expired == 'true' ) {
  		 $(prompt).dialog('open');
       return;
  	}
  });

}