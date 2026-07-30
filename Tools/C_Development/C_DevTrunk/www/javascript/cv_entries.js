

$(document).ready(function(){
  
  init_version_group();
  init_copy_sql();
  init_toolbar();
  init_jira_links();
  init_mversion_dropdown();

  $(window).scroll(function(){
    check_toolbar_position()
  });


});

function init_copy_sql() {
  $(".entry_footer .copy_sql_btn").each(function(index, element){
    $(this).click( function(){
      copy_sql(this);
    });
  });

  $("#copy_sql_area .close_btn").click(function(){
    $("#copy_sql_area").hide();
  })
}


function init_jira_links () {
  $("a[href$='browse/0']").each(function(index, element){
     $(element).hide();
  });  
}



function init_toolbar () {
  check_toolbar_position();
  var jump_input = $("#jump_to_cv");


  $(jump_input).keyup(function(event){
     var key = event.which;
     var version = $("#jump_to_cv").val();
     if (key == 13 || version.match(/^[\d]{4}$/)) {
      $("#jump_to_cv").val('');
       if ($("#entry_" + version).length) {
            $('html, body').animate({
              scrollTop: $("#entry_"+ version).offset().top,
            }, 1000);
       }
     }


  });

  $("#uncheck_sql").click(function(){

      $("[name=copy_sql]:checked").each(function(index, element) {
          $(this).attr('checked', false);
      });
  });
}


function init_mversion_dropdown () {

  var dropdown = $("#mversion");

  if (!$(dropdown).length) {
    return;
  }


  $(dropdown).change(function(event) {
    $("#mversions-form").submit();
  });

}


function init_version_group () {

  // If only 1 group don't hide it
  if ($(".version_group").length < 2) {

       $(".version_group .version_entries").show();
       $(".version_group .header_info img").attr('src', 'images/asc.gif');


      $(".version_group .header_info").click(function(){

      var entries = $(this).parent().find(".version_entries");
      
      $(entries).fadeToggle(1000, 'swing', function(){
          if( $(this).css("display") == 'none' ){
            $(this).parent().find("img").attr('src', 'images/desc.gif');
          }
          else {
            $(this).parent().find("img").attr('src', 'images/asc.gif');
          }
          
      });
      
      
    });
       return;


  }





  $(".version_group .header_info").each(function(index, element){
    $(this).click(function(){

      var entries = $(this).parent().find(".version_entries");
      
      $(entries).fadeToggle(1000, 'swing', function(){
          if( $(this).css("display") == 'none' ){
            $(this).parent().find("img").attr('src', 'images/desc.gif');
          }
          else {
            $(this).parent().find("img").attr('src', 'images/asc.gif');
          }
          
      });
      
      
    });
  });
}




function check_toolbar_position() {
  var toolbar = $("#cv_entries_toolbar");
  var left_distance = $(window).scrollLeft();

  if (left_distance > 0) {
     $(toolbar).css('left', -1 * left_distance);
  } else {
     $(toolbar).css('left', '0');
  }

}


function copy_sql (element) {
	// Search through each entry and append the sql to the hidden textarea
   $("#copy_sql_area #copy_sql_textarea").val('');
   $(":checkbox:checked").each(function(){

      var version = $(this).parent().parent().attr('id').replace('entry_', '');
      var sql = $(this).parent().find("#copy_sql_" + version).text();
      $("#copy_sql_area #copy_sql_textarea").val($("#copy_sql_area #copy_sql_textarea").val() + sql);

   });

   $("#copy_sql_area").show();
   $("#copy_sql_area #copy_sql_textarea").select();
}

