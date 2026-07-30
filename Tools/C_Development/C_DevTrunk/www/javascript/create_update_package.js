


$(document).ready( function(){

   $("input[name='cv_range']").click( function() {
   	  $("#limit_cv_range").slideToggle(1000, '', function(){

        // Clear cv range numbers on hide
   	  	if( $(this).css('display') == 'none' ){
   	  		$("input[name='start_cv_range']").val('');
          $("input[name='end_cv_range']").val('');
   	  	}

   	  });
   });


   if ($("input[name='start_cv_range']").val() == '' && $("input[name='end_cv_range']").val() == '') {
   	   $("#limit_cv_range").hide();
   }




   if( $("#streams").val() != 'default' ){
      load_labels();
   }


   $("input[name='submit']").click( function(e){ validate_update_package_form(e); } );


   $("#streams").change( function(){ load_labels(); });
 });



function load_labels () {
   	  var stream_name = $("#streams").val();


      $.post('/ajax/update_package.ibx', {method: 'get_labels', stream : stream_name}, function(data, status, xhr) {
         if(status != 'success') {
             alert(status);
         }

         
         var json = $.parseJSON(data);

         var labels = $('#labels');
         $(labels).empty();

         if(json[0]['label_name'] == null) {
         	  alert("No versions");
         	  return;
         }

				
				$(labels).append('<option value="default" selected="selected">Select ' + stream_name + ' Version</option>');
         $.each(json, function(index, label) {
            if(label.label_name == null) {
              alert('No valid versions');
            	return;
            }
           
         	  $(labels).append(
         	  	    $('<option>', 
         	  	    { 
                   value: label.label_name, 
                   text:label.label_name
                  })
         	  );
         });

       });
}


function validate_update_package_form (e) {

   var stream = $("#streams");
   var label  = $("#labels");
   var mversion = $("select[name='mversion']");


   var errors = 0;
  
   if ( $(stream).val() == 'default') {
       alert("Select Stream!");
       mark_error(stream);
       errors++;
   } else {
   	   clear_error(stream);
   }

   if ( $(label).val() == 'default') {
       alert("Select Version!");
       mark_error(label);
       errors++;
   } else {
   	   clear_error(label);
   }


   if ( $(mversion).val() ==  'default') {
   	   alert("Input a Major Version!");
   	   mark_error(mversion);
   	   errors++;
   } else {
   	   clear_error(mversion);
   }

   if(errors) {
       e.preventDefault();
   }


}

function mark_error (input) {
  $(input).css('border', '2px solid red');
}


function clear_error (input) {
	$(input).css('border', '1px solid green');
}