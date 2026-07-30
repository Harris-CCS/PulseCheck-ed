// Info for managing barcode implementation
var barcode = {

  messages : {
    confirmPat : 'Confirm Patient',
    confirmMed : 'Confirm Medication',
    patConfirmed : 'Patient Confirmed',
    patMismatch  : 'Patient does not match!',
    medSubmitted : 'Medication Submitted'
  },

  type : "",
  destination : "4x",
  target : "window",

  field : {
    patient : 0,
    drug : 1
  },

  formSubmitted : false,

  handlers : {
    patBarcodeClick : function(event) {
        barcode_clear(event, barcode.field.patient);
    },
    patBarcodeCheck : function(event) {
      barcode_check(event, barcode.field.patient);
    },
    drugBarcodeClick : function(event) {
      barcode_clear(event, barcode.field.drug);
    },
    drugBarcodeCheck : function(event) {
      barcode_check(event, barcode.field.drug);
    }
  },

  init : function() {
    this.$patBarcode = $("input[name='pat_bc']");
    this.$patBarcodeMessage = $("#pat_bct");
    this.$drugBarcode = $("input[name='drug_bc']");
    this.$drugBarcodeMessage = $("#drug_bct");
    this.$drugBarcodeContainer = $("#drug_bcd");

    this.$patBarcode
      .click(barcode.handlers.patBarcodeClick)
      .keydown(barcode.handlers.patBarcodeCheck);
    
    this.$drugBarcode
      .click(barcode.handlers.drugBarcodeClick)
      .keydown(barcode.handlers.drugBarcodeCheck);

    var display = (barcode.type == 'P') ? 'none' : 'inline';
    this.$drugBarcodeContainer.css({display : display});

    (barcode.type == 'P') ? this.$patBarcode.focus() : this.$drugBarcode.focus();
  }

};


function barcode_check (event, field) {

  if (barcode.formSubmitted) {
    return false;
  }

  var keyCode = null;

  keyCode = event.keyCode;

  if (keyCode != 13) {
    return;
  }


  // The following code only runs when the 'return' key is detected
  if (field == barcode.field.patient) {


    if (barcode.$patBarcode.val() == "") {
      return false;
    }


    if (barcode.$patBarcode.val() == currentPatient['PAT.ACCTNUM'] 
          || barcode.$patBarcode.val() == currentPatient['PAT.MEDREC']
          || barcode.$patBarcode.val() == currentPatient['PERSON']) {
      barcode_clear( null, barcode.field.drug );

      barcode.$patBarcodeMessage.text(barcode.messages.patConfirmed);
      barcode.$patBarcodeMessage.addClass("select_info");

      barcode.$drugBarcodeContainer.show();

      barcode.$drugBarcode.focus();
    }
    else {
      barcode.$patBarcodeMessage.text(barcode.messages.patMismatch);
      barcode.$patBarcodeMessage.addClass("strong_info");
      barcode.$drugBarcodeContainer.hide();
    }
  }
  else {
      
      if (barcode.$drugBarcode.val() == "") {
        return false;
      }

      barcode.$drugBarcodeMessage.text(barcode.messages.medSubmitted);
    
      barcode.$drugBarcodeMessage.addClass("select_info");

      barcode.formSubmitted = true;

      var location = "ibex" + barcode.destination + ".ibx?p=" + currentPatient['IBEX']
                        + "&bcpat=" + (barcode.$patBarcode.val() || '')
                        + "&bcdrug=" + (barcode.$drugBarcode.val() || '')
                        + "#bc_match";
      
      if (barcode.target == "window") {
        window.location.href = location;
      } else {
        var frame = barcode.target.replace(/^top\./, "");
        window.top[frame].location.href = location;
      }


      return;
  }

}



function barcode_clear (event, field) {
  barcode.formSubmitted = false;

  if (field == barcode.field.patient) {

      barcode.$patBarcode.val("");
      barcode.$patBarcodeMessage
          .text(barcode.messages.confirmPat)
          .addClass('norm_info')
          .removeClass("strong_info")  
          .removeClass("select_info"); 

      $("#drug_bcd").hide();

  }
  
  barcode.$drugBarcode.val("");
  barcode.$drugBarcodeMessage
      .text(barcode.messages.confirmMed)
      .addClass("norm_info")
      .removeClass("strong_info")
      .removeClass("select_info");
        

}

function drug_message (className, message) {
  barcode.$drugBarcodeMessage
    .removeClass("strong_info")
    .removeClass("select_info")
    .addClass(className)
    .text(message);
}

