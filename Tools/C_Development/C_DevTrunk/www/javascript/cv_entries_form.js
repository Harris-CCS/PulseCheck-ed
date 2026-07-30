$(document).ready(function(){



  $("#loader").hide();
  $("form input[type=submit]").removeAttr('disabled');

  $(".form_section").each(function(index, element){
    if( $(this).find('.section_title').text() != 'Description' ) {
       var should_hide = 1;
    	 // Only hide panel if all inputs within it are empty
    	 $(this).find("textarea, input[type=checkbox]:checked").each(function(index, element){

        if($(element).attr('type') == 'checkbox') {
            should_hide = 0;
            return true;
        }

    	 	if($(element).val().length > 0) {
            should_hide = 0;
    	 	}
    	 });

    	 if(should_hide == 1) {
    	 	 $(this).find(".content").hide();
    	 }
       

       $(this).find(".header").click(function(){
       	  hide_section( $(this).parent() );
       })
    }
  });

  $("input[name=version]").keyup(function() {

  	var version = $("input[name=version]").val();
  	if (version.length == 0) {
  		return;
  	}

    if (version.match(/[^\d]+/) ){
    	return;
    }

    var new_breadcrumbs = $(".breadcrumbs").html().replace(/\([\d]+\)/, '(' + version + ')');
    $(".breadcrumbs").html(new_breadcrumbs);

  });


  $("form").submit(function(e){

  	 e.preventDefault();

     var form_type = $(this).attr('name');

     var button_text = 'CV Entry Successfully Added &#x2713;';
     var method_name = 'save_entry';

     if (form_type == 'edit_cv_entry') {
        button_text = 'CV Entry Successfully Updated &#x2713;';
        method_name = 'save_entry';
     }

     if (form_type == 'cv_entry_batch') {
        button_text = 'CV Entry Range Added &#x2713;';
        method_name = 'batch_cv';
     }

     if (validate_form(form_type) != 0) {
     	return;
     }
 
     var form_values = $(this).serialize();
  
       $(this).find('input[type=submit]').fadeToggle();
       $("#loader").fadeToggle();
       
     $.post('/ajax/save_cv_entry.ibx', {method:method_name, form_data: form_values}, function(data, textStatus, xhr) {
     

       
       var response = convert_to_json(data);

       if (response == 'false') {
         alert( 'There was an error, please contact the webmaster.' );
         restore_form_buttons();
         return;
       }

       if(response.error == 'true') {
         alert( response.error_message );
         restore_form_buttons();
         return;
       } 
       var btn = $("form input[type=submit]");
       $(btn).css({ border: '1px solid green', color: 'green' });
       $(btn).val($("<div>").html(button_text).text());
       $(btn).attr('disabled', 'disabled');
       
       $("#loader").fadeToggle();
       $(btn).fadeToggle();
 
       if (form_type == 'cv_entry') {
         create_another_entry();
       }

     });

    
  })

});


function create_another_entry () {
  var box = $('#create_another_entry');

  if(! $(box).hasClass('ui-dialog') ) {
    $(box).dialog({
      resizable : false,
      height    : 200,
      modal     : true,
      buttons   : {
        'Yes' : function(){
                   reset_form();
                   $(this).dialog('close');
                },
        'No'  : function(){
                   $(this).dialog('close');
                }
      }
    });
  }

  $(box).dialog('open');
}

function reset_form () {
   $("form input[type='submit']").removeAttr('disabled').val('Create Entry');
   $("#target_group").removeClass('form_noerror');

   $("form[name='cv_entry'] input, form[name='cv_entry'] textarea, form[name='cv_entry'] select")
     .each( function(index, element){
        var type = $(this).prop('tagName');
        $(this).removeClass('form_noerror');
        if (type == 'INPUT') {

            if ($(this).attr('name') == 'version') {

              var new_number = parseInt($(this).val()) + 1;
              $(this).val( new_number );
              return true;

            }

            if ($(this).attr('type') == 'submit') {
              return true;
            }

            if ($(this).attr('name') == 'mversion') {
              return true;
            }

            if ($(this).attr('type') == 'checkbox' || $(this).attr('type') == 'radio'){
              $(this).attr('checked', false);
            }

            $(this).val('');
        } else if (type == 'SELECT') {
          $(this).find('option:selected').attr('selected', false);
          $(this).find('option:first-child').attr('selected', true);

        } else if (type == 'TEXTAREA') {
           $(this).val('');
        }


     });
}



function convert_to_json (data) {
 try {
    return $.parseJSON(data);
 } catch (e) {
     return 'false';
 }
}

function restore_form_buttons() {
  $("form input[type=submit]").fadeToggle();
  $("#loader").fadeToggle();
}



function hide_section( element ) {
	$(element).find(".content").slideToggle(800);
}



var errors = 0;
function validate_form (form_type) {

  var form = $("form");
  var detailed_check = ['cv_entry', 'edit_cv_entry'];


  // First check each automatically required field
  $(form).find('.required').each(function(index, element){
  	if($(this).val().length == 0) {
  		form_error(this);
  	} else {
  		form_noerror(this);
  	}
  });

  if (detailed_check.indexOf(form_type) == -1) {
      $("form input[type=submit]").removeAttr('disabled');
      return errors;
  }


  // Conditional require field check
  if ($(form).find('#script').val().length > 0) {
  	 var script_target = $(form).find("input[name=target]");
  	 if ($(script_target).filter(":checked").val() == undefined ){
        form_error ("#target_group");
     } else {
     	  form_noerror("#target_group");
     	  form_noerror("#script");
     }
  }

  $("form input[type=submit]").removeAttr('disabled');
  return errors;
}


function form_error (element) {
	errors++;
  $(element).removeClass('form_noerror').addClass('form_error');
}


function form_noerror (element) {
  $(element).removeClass('form_error').addClass('form_noerror');
}