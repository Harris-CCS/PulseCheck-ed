var ad_cache = new Array();



$(document).ready(function() {




  init_cache_data();
  init_query_data();
  init_form();

});



function init_cache_data () {
  $("#username").addClass('ui-autocomplete-loading');
  $.post(WEBROOT + 'ajax/admin.ibx', {method: 'get_all_users'}, function(data, textStatus, xhr) {
     var response = parse_json_data( data );
     $("#username").removeClass('ui-autocomplete-loading');
     if(check_json_error(response)) {
        return;
     }

     ad_cache = response.users;  
  });
}




function init_form () {
  var form = $("form");

  if ($(form).attr('name') == 'add_user_form') {
    $("#group").attr('disabled', 'disabled');
  }

  $("#submit").hide();


  $("form").submit(function(event){
    event.preventDefault();
    var form = $("form");

    var method_name = 'add_member';
    if( $(this).attr('name') == 'remove_user_form' ) {
       method_name = 'remove_member';
    }
      

      var form_data = $(form).serialize();
      $.post(WEBROOT + 'ajax/admin.ibx', {method: method_name, 'form_data':form_data}, function(data, textStatus, xhr) {
          var response = parse_json_data( data );
          if (check_json_error( response )) {
            return;
          }
      
          if ($("form").attr('name') == 'remove_user_form') {
            alert("Removed " + response.username);
          } else {
            alert("Added " + response.username);
          }
          
      });


  });
}





function init_query_data() {
  


  $("#username").autocomplete({
    minLength: 2,
    source: function (request, response) {
          $("#username").addClass('ui-autocomplete-loading');

          var term = request.term;
          var regex = new RegExp( term, "i");

          var users = new Array();

          for (var i = 0; i< ad_cache.length; i++) {
             if (ad_cache[i].match( regex )) {
               users.push(ad_cache[i]);
             }

          }


          if (users.length > 0) {
            response( users );

          }

          $("#submit").hide();
          $("#group").attr('disabled', 'disabled');

          $("#username").removeClass('ui-autocomplete-loading');

    
    },
    select: function( event, ui ) {
       var name = ui.item.value;

       $("#group").addClass('ui-autocomplete-loading-select');
       $.post(WEBROOT + 'ajax/admin.ibx', {method:'get_user_group', full_name:name}, function(data, textStatus){
          $("#group").removeClass('ui-autocomplete-loading-select');

          var response = parse_json_data(data);

          if (response == 0) {
            alert("Could not get details for " + name);
            return;
          }



          if ($("form").attr('name') == 'remove_user_form') {
            remove_user_form( response );
          } else {
           var in_group = add_new_user_form( response );
           if (in_group) {

              return;
           }
          }
        
          if( $("#submit").css('display') == 'none') {
             $("#submit").fadeToggle();
          }
          

       });
    }
  }
  );
}



function remove_user_form (response) {
  $("#group").val( response.group_type );
}


function add_new_user_form (response) {
   if (response.group_type != 'None') {
      $("#warning_area").html("<br /><strong>"+ $("#username").val() + 
                            "</strong> is already part of the <strong>" + response.group_type + 
                            "</strong> group. Must remove first.");
      return 1;
   }

   $("#warning_area").html('');

   $("#group option[value=" + response.group_type + "]").attr('selected', 'selected');
   $("#group").removeAttr('disabled');
   return 0;
}