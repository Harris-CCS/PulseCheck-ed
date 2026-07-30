

$(document).ready(function($) {
  $("#merge_results").hide();
  $("#loader").hide();

  // If user autoselected a non-default value run this on page load
  get_service_pack_streams(null, $("#parent_stream"));

  $("#parent_stream").change(function(event) {
      get_service_pack_streams(event, this);
  });


  $("#servicepack_stream_creator").submit(function(e){
      e.preventDefault();
      create_stream();
  });

  
});



function create_stream() {

  var method = 'create_service_pack_stream';
  var required_fields = ["parent_stream", "base_service_pack", "new_service_pack", "jira_name"];
  var value = '';
  var success = true;
  for (var i=0; i<required_fields.length; i++) {
    value = $("#" + required_fields[i]).val();
    if ( value == null || value.length == 0 || value == 'default'){
      $("#" + required_fields[i]).css("border", "1px solid red");
      success = false;
    }
    else {
      $("#" + required_fields[i]).css("border", "1px solid green");
    }
  }

  if (!success) {
    return false;
  }


  $("#loader").fadeToggle();
  
  var form_values = $("#servicepack_stream_creator").serialize();
  $.post(WEBROOT +'ajax/streams.ibx',{'method' : method, form_data : form_values} , function(data, textStatus, xhr) {
      var response = parse_json_data( data );

      if (check_json_error(response)) {
         alert("Could not get service pack streams");
         $("#loader").fadeToggle();
         return;
      }

      // If the stream was created already, we have a success, alert user
      if (response.exists != null) {
        //alert("Stream " + $("#new_service_pack").val() + " was created already, now merging...");
      
        $("#confirm_merging_dialog").dialog({
           resizable: true,
           height: 300,
           width: 400,
           modal: true,
           buttons: {
              "OK": function(){ $(this).dialog("close");
                                merge_changesets(form_values);

                              },
              "Cancel" : function() {   $(this).dialog("close");
                                        $("#loader").fadeToggle();
                                    }
           }
        });


      } else {
        // Successful creation of service pack stream
        alert("Service Pack Stream Created.");
        merge_changesets(form_values);
      }




  });


}


// Resolve all tickets and merge if no conflicts, skip over ticket files that have conflicts on resolve
function merge_changesets(form_values) {

  $.post(WEBROOT +'ajax/streams.ibx',{'method' : 'merge_tickets', form_data : form_values} , function(data, textStatus, xhr) {
    var response = parse_json_data( data );

      if (check_json_error(response)) {
         alert("Could not get service pack streams");
         $("#loader").fadeToggle();
         return;
      }




      var $mergeDiv = $("#merge_results");
      $mergeDiv.show();
      $conflictTable = $mergeDiv.find("#conflicts");

      $.each(response.conflicts, function(index, val) {
         $conflictTable.find("> tbody:last")
            .append("<tr>")
              .append('<td>'+ val.ticket + '</td>' ,
                      '<td>'+ val.file + '</td>', 
                      '<td>'+ val.mergeDetails + '</td>');
      });


      $successTable = $mergeDiv.find("#successes");

      $.each(response.success, function(index, val) {
         $successTable.find("> tbody:last")
            .append("<tr>")
              .append('<td>'+ val.ticket + '</td>' ,
                      '<td>'+ val.file + '</td>', 
                      '<td>'+ val.mergeDetails + '</td>');

      });


      $("#loader").fadeToggle();

      $('html, body').animate({
        scrollTop: $("#merge_results").offset().top,
      }, 500);

  });
}



function get_service_pack_streams (event, self) {

  var parent_stream = $(self).val();
  if (parent_stream == 'default') {
    return;
  }
  
  $.post(WEBROOT + 'ajax/streams.ibx', {method: 'get_service_pack_streams', 'parent_stream' : parent_stream}, function(data, textStatus, xhr) {
      var response = parse_json_data( data );

      if (check_json_error(response)) {
         alert("Could not get service pack streams");
         return;
      }


      if (response.error == 'true') {
        alert(response.error_message);
        return;
      }


      var $service_packs = $("#base_service_pack");
      $service_packs.empty();
      $.each(response.streams, function(key, value) {
        key = value.replace(' ', '_');
        value = value.replace('_', ' ');
        $service_packs.append($("<option>", {value : key})
        .text(value));

      });



  });
}

