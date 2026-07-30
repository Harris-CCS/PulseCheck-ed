$(document).ready(function(){



  $("#package").change(function(){get_checksum()});
  $("#checksum").hide();
  get_checksum();
  

  $("#download_link").click(function(e){
      download_package(e); 
  });



});








function download_package (event) {
   var package = $("#package :selected").text();



   if(package == 'Select Version') {
     event.preventDefault();
     return;
   }

   var link = $("#download_link");
   $(link).attr('href', 'download_update_package.ibx?package=' + package);





   
   

}


function get_checksum () {
 
  var package_name = $("#package :selected").text();

  if (package_name == 'Select Version') {
     
     return;
  }


   $.post(WEBROOT + 'ajax/update_package.ibx', {method:'get_checksum', package:package_name}, function(data, status){
       var response = parse_json_data(data);

       if (response == 0) {
        alert("Network error.");
        return;
       }
       if (response.error == 'true') {
        alert(response.error_message);
        return;
       }


      var checksum = $("#checksum");
      $(checksum).text('Checksum: ' + response.checksum);
      $(checksum).show();
       


   });
}




