$(document).ready(function(){





  $("#download_link").click(function(e){
      download_executable(e); 
  });



});








function download_executable (event) {
   var executable = $("#executable :selected").text();



   if(executable == 'Select Version') {
     event.preventDefault();
     return;
   }

   var link = $("#download_link");
   $(link).attr('href', 'downloads/download_executables.ibx?executable=' + executable);





   
   

}




