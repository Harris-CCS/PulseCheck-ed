// Object to handle the query managers
var queryManager = {
  
  validateForm : function($form) {
      var $queryType = $("#displaytypeselect :selected");

      if ($queryType.length < 1) {
        return true;
      }
    
      if ($queryType.val() == "number") {
          var $maxValue = $("#maxval");

          if ($maxValue.val() == "") {
             alert("Please enter a query maximum value.");
             return false;
          }
          return true;
      }


      return true;
    
  },


  admissionRequest : {

  },

  orders : {

  }

};
