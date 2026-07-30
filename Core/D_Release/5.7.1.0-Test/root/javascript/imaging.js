var canAddImages = false;
var already_clicked = false;
var scanWasStarted = false;     // Indicates whether a scan was started since the applet was opened. When the applet is closed, this should be set to false.
var currentlyScanning = false;  // Indicates whether a scan is currently in progress.
var clickedPrint = false;

if (typeof enableTabsAndSubmits == 'undefined') {
  loadJS('javascript/forms.js');
}

function initImagingPage() {
  var $select = $('#select');
  var $menu = $('#device_loop');
  var $deviceItem = $('.device_item');
  var $capture = $('#newscan_btn');
  var $pulseCheckScanner = $('#PulseCheckScanner');
  var $deviceSelection = $('#device_selection');
  var $descInput = $('#desc_input');
  var $uploadFile = $('#uploadfile');
  var $browseBtn = $('#browse_btn');
  var MP_SCANNER_ID = $('#multipage_scanner_id').val();

  // Need to fire an additional click event since the file browse dialog loses focus for some reason.
  $browseBtn.click(function() {
    $uploadFile.click();
  });

  $capture.button().bind('mouseleave', function() {
    if (!$(this).prop('disabled')) {
      $(this).addClass('ui-state-active');
    }
  });

  $select.button({
    text: false,
    icons: { primary: 'ui-icon-triangle-1-s' }
  });

  $select.click(function(event) {
    $menu.show();
    $menu.position({
      my: 'left top',
      at: 'left bottom',
      of: $capture,
      collision: 'none none'
    });
    $menu.css('z-index', 3);
    $(document).one('click', function() {
      $menu.hide();
    });
    event.stopPropagation();
  });

  $menu.buttonset().menu();

  $deviceItem.click(function() {
    var id = $(this).prop('id').replace('device_item_', '');

    if (id == MP_SCANNER_ID) {
      if (check_desc()) {
        if ($pulseCheckScanner.html().length == 0) {
          launchScanClient();
          enableOrDisableCapture();
          $capture.button('disable');
        }
      } else {
        $deviceSelection.val($(this).prop('opt_val'));
        $descInput.focus();

        $capture.click(function() {
          if ($deviceSelection.val() == MP_SCANNER_ID && $pulseCheckScanner.val().length == 0) {
            launchScanClient();
          } else {
            already_clicked = false;
          }
        });
      }

      setCaptureText($(this).prop('opt_desc'));
      setDeviceType($(this).prop('opt_type'));
      $deviceSelection.val($(this).prop('opt_val'));
    } else {
      closeScanClient();
      setCaptureText($(this).prop('opt_desc'));
      setDeviceType($(this).prop('opt_type'));
      $deviceSelection.val($(this).prop('opt_val'));
      already_clicked = false;
      $capture.button('enable');
    }
    
    enableOrDisableCapture();
    $menu.hide();
    
    return false;
  });

  $capture.click(function() {
    if (!already_clicked) {
      if ($deviceSelection.val() == MP_SCANNER_ID && $pulseCheckScanner.val().length == 0) {
        $capture.button('disable');
        launchScanClient();
      } else {
        return true;
      }
    }
  });

  $('a[allow_nav]').click(function(event) {
    ow($(this).attr('ibex'), $(this).attr('losecs'));
    event.preventDefault();
  });

  $(window).bind('beforeunload', function(event) {
    if (currentlyScanning) {
      return "Warning: If you navigate away from the page while a scan is in progress, you may lose your scan.";
    }
  });

  $(window).bind('unload', function(event) {
    if (scanWasStarted) {
      deletePages();
    }
  });
}

// Change the appearance of the page when an "Add Page" link is clicked
function addPage(chosenLinkElem) {
  if (scanWasStarted) {
    return false;
  }

  var linkElem = chosenLinkElem;
  
  var allLinks = document.getElementsByName('add_page');
  for(var i=0; i<allLinks.length; i++) {
    var $curLink = jQuery(allLinks[i]);
    // Find a bolded "Add Page" link on the screen if the user did not click on one
    if (allLinks[i].style.fontWeight == 'bold' && !chosenLinkElem) {
      linkElem = allLinks[i];
    }
    
    // Remove bolding from all but the clicked "Add Page" link
    if (allLinks[i] != linkElem) {
      allLinks[i].style.fontWeight = '';
      if($curLink.attr('prevTitle')) {
        $curLink.attr('title', $curLink.attr('prevTitle'));
      }
    }
  }

  // If the user clicked on an "Add Page" link to trigger this, clear out any checkbox selections.
  // If we did not find a bolded "Add Page" link on the screen, just return.
  if (chosenLinkElem) {
    var $allCbx = jQuery('#sel_all_cbx');
    if ($allCbx.length) {
      $allCbx.removeAttr('checked');
      select_all($allCbx.get(0));      
    }
  } else if (!linkElem) {
    return;
  }
  
  var $actElem = jQuery('#action_txt');
  var $searchElem = jQuery('#desc_input');
  var $doctElem = jQuery('#doct');
  var $docInitialPageCountElem = jQuery('#doc_initial_page_count');
  var $docLosecsElem = jQuery('#doc_losecs');
  var $linkElem = jQuery(linkElem);
  var $pulseCheckScanner = jQuery('#PulseCheckScanner');

  if (!$actElem.attr('default_txt')) {
    $actElem.attr('default_txt', $actElem.html());
  }
  if (linkElem.style.fontWeight == 'bold') {
    $linkElem.attr('title', $linkElem.attr('prevTitle'));
    linkElem.style.fontWeight = ''; 
    $actElem.html($actElem.attr('default_txt'));
    $searchElem.val('');
    $searchElem.css('visibility', '');
    $searchElem.focus();
    $doctElem.val('');
    $docInitialPageCountElem.val('0');
    $docLosecsElem.val('0');
  } else {
    linkElem.style.fontWeight = 'bold'; 
    if (!$linkElem.attr('prevTitle')) {
      $linkElem.attr('prevTitle', $linkElem.attr('title'));
    }
    $linkElem.attr('title', 'Click to cancel Add Page');
    $actElem.html("You are adding a page to '" + htmlEncode($linkElem.attr('doc')) + "'");
    $searchElem.val('');
    $searchElem.css('visibility', 'hidden');
    $doctElem.val($linkElem.attr('doc_key'));
    $docInitialPageCountElem.val($linkElem.attr('doc_page_count'));
    $docLosecsElem.val($linkElem.attr('doc_losecs'));
  }

  if ($pulseCheckScanner.html().length > 0) {
    $pulseCheckScanner.html('');
    launchScanClient();
  }
  
  enableOrDisableCapture();
}

// Load popup iframe for preview of camera image
function camPreview(ibex, deviceNum) {
  if (typeof popup == 'undefined') {  
    loadJS('javascript/popup_iframe.js');
  }
  parent.camPreviewIFrame = popup({
    'padding' : '0',
    'blanketOpacity' : '.4',
    'url' : 'ibex1v.ibx?p=' + ibex + '&c=' + deviceNum,
    'size' : POPUP_MINIMUM,
    'animated' : false,
    'ignoreRedirect' : true
  });
}

// Make sure a document description has been provided before scan/upload
function check_desc() {
  var doc_cnt = document_count();
  if(doc_cnt == 0) {
    alert('Please select a document or enter a description');
    return false;
  }
  if(doc_cnt > 1) {
    alert('Only one document or one description allowed');
    return false;
  }
  return true;
}

// Make sure a capture device has been chosen before scan
function check_scan() {
  var gcheck = false;
  if(check_desc() == false) {
    return false;
  }
  if(!device_picked()) {
    alert('Please select a Capture device');
    return false;
  }
  return true;
}

// Check file upload requirements and change form encoding if necessary
function change_encoding() {
  if(check_desc() == false) {
    return false;
  }
  if (/\S/.test(document.forms["newscan"].hfilename.value)) {
    document.forms["newscan"].encoding = "multipart/form-data";
    document.forms["newscan"].submit();
  } else {
    alert('Select a file to upload');
    return false;
  }
}

// Make sure at least one document checkbox is checked before submitting a print
function check_print() {
  if (jQuery('input[name=ps]:checked').size() < 1) {
    alert('Select a document to print');
    return false;
  }
  clickedPrint = true;
  return true;
}

// Boolean return for whether or not the user has selected a scanner/camera device
function device_picked() {
  if (!document.forms["newscan"]) {
    return true;
  }
  return (/\S/.test(document.forms["newscan"].s.value));
}

// Retrieve a count of document descriptions
function document_count() {
  if (!document.forms["newscan"]) {
    return;
  }
  var dfe = document.forms["newscan"].elements;
  var doc_cnt = 0;
  if(/\S/.test(dfe["desc"].value) && dfe["desc"].value != dfe["desc"].placeholder) {
    doc_cnt++;
  }
  if(typeof(dfe["doct"]) != "undefined" && /\S/.test(dfe["doct"].value)) {
    doc_cnt++;
  }
  
  return doc_cnt;
}

// Enable or disable image capture based on various requirements
function enableOrDisableCapture() {
  var doc_cnt = document_count();
  var $capture = jQuery('#newscan_btn');
  var picked_device = device_picked();
  var device_selection = $('#device_selection').val();
  var MP_SCANNER_ID = $('#multipage_scanner_id').val();
  var $pulseCheckScanner = $('#PulseCheckScanner');
  var $descInput = $('#desc_input');
  var ttl;
  if ((doc_cnt == 1 && picked_device)
      || (MP_SCANNER_ID == device_selection
          && $descInput.attr('class').indexOf('placeholder_text') == -1
          && $pulseCheckScanner.html().length == 0)
     ) {
    enableTabsAndSubmits('newscan_btn');
    $capture.addClass('ui-state-active');
    $capture.css('cursor', 'pointer');
    ttl = $capture.attr('captureTitle');
  } else {
    disableTabsAndSubmits('newscan_btn');
    $capture.css('cursor', 'default');
    var ttlStart = canAddImages ? 'Choose a document to add a page or enter' : 'Enter';
    ttl = ttlStart + ' a description above, and select a device from this drop down';
    if (picked_device && doc_cnt != 1) {
      ttl = ttlStart + ' a description above';
    } else if (doc_cnt == 1 && !picked_device) {
      ttl = 'Select a device from this drop down';
    }
  }
  $capture.attr('title', ttl);
}

// Enable or disable image printing based on provided boolean flag
function enableOrDisablePrint(bool) {
  if (scanWasStarted) {
    disableTabsAndSubmits('selectform');
    return;
  }

  if (bool) {
    addPage();    
    enableTabsAndSubmits('selectform'); 
  } else {
    disableTabsAndSubmits('selectform');
  }
}

// Enable or disable image upload based on presence of upload file
function enableOrDisableUpload() {
  if (!/\S/.test(document.forms["newscan"].filename.value) || 
      !/\S/.test(document.forms["newscan"].hfilename.value)) {
    disableTabsAndSubmits('upload_btn');
  } else {
    enableTabsAndSubmits('upload_btn');    
  }
}

// Open the image viewer popup
function ow(ibex, losecs) {
  var ut = "ibex1x.ibx?p=" + ibex + "&l=" + losecs + "&pg=1&m=i&pu=y";
  newWindow = window.open(ut,"ibex1x",'toolbar=0,location=0,status=0,menubar=no,scrollbars=yes,resizable=yes,height=600,width=800,alwaysRaised=yes');
}

// Select/clear all image printing checkboxes
function select_all(cbx) {
  var dfe = document.forms["selectform"].elements;
  var canPrint = false;
  for (var i = 0; i < dfe.length; i++) {
    if (dfe[i].name == "ps") {
      dfe[i].checked = cbx.checked;
      if (dfe[i].checked) {
        canPrint = true;
      }
    }
  }
  
  var newTitle = cbx.title;
  newTitle = cbx.checked ? newTitle.replace(/^Select/, 'Clear') : newTitle.replace(/^Clear/, 'Select');
  cbx.title = newTitle;
  enableOrDisablePrint(canPrint);
}

// Set the text for the image capture button
function setCaptureText(txt) {
  var $btn = $("#newscan_btn");
  var newText = "Capture From " + htmlDecode(txt);
  $btn.attr('title', newText);
  $btn.attr('captureTitle', newText);
  if(newText.length > 31) {
    newText = newText.substring(0, 28);
    newText = newText.replace(/ +$/, '');
    newText += '...';
  }
  $btn.val(newText);
}

// Set the type for the chosen capture device
function setDeviceType(dType) {
  var $typeElem = jQuery('#device_type');
  var $colorsElem = jQuery('#color_options');
  $typeElem.val(dType);
  $colorsElem.css('visibility', (dType == 'O' ? '' : 'hidden'));
}

// Set whether or not the user can add pages to images
function setImageAddition(bool) {
  canAddImages = bool; 
}

// Only allow a single click
function single_click() {
  var deviceSelection = $('#device_selection').val();
  var multipageScannerId = $('#multipage_scanner_id').val();

  var ret = true;
  if (already_clicked == true) {
    ret = false;
  }

  // Check if the multipage scanner is selected.
  // If it is selected, return false so the form doesn't submit.
  // The form shouldn't submit with multipage scanner; the Java applet will handle it.
  // But if we came here from the user clicking Print, ignore the scanner device stuff.
  if ( !clickedPrint && deviceSelection == multipageScannerId) {
    ret = false;
  }

  already_clicked = true;
  
  disableTabsAndSubmits('selectform');
  disableTabsAndSubmits('newscan');
  clickedPrint = false;
  return ret;
}


var appletLaunchTimeoutLimit = false;
// Launch the multipage scanner client.
function launchScanClient() {
  var $appletDiv = $('#PulseCheckScanner');
  var docInitialPageCount = $('#doc_initial_page_count').val();
  var docLosecs = $('#doc_losecs').val();

  if (!String.prototype.trim) {
    String.prototype.trim = function () {
      return this.replace(/^\s+|\s+$/gm, '');
    };
  }

  // Gather session cookie seedG77a.
  var cookies = document.cookie.split(';');
  var cookieParts;
  var authToken = false;
  for (var i = 0; i < cookies.length; i++){
    cookieParts = cookies[i].split('=');
    if (cookieParts[0].trim() == 'seedG77a'){
         authToken = cookieParts[1].trim();
         break;
    }
  }

  // User needs to be logged in.
  if (authToken === false) {
    alert('Please log in');
    return;
  }

   // Applet object embed to be placed on the page.
  var html = '<applet codebase="pulsecheckScanner/Resources"'
              + 'code="PulseCheckScannerApplet.class"'
              + 'archive="'
                + 'pulsecheckscanner-5.4.jar,'
                + 'JTwain.jar,'
                + 'jia-core.jar,'
                + 'json-simple-1.1.1.jar,'
                + 'commons-codec-1.6.jar,'
                + 'commons-logging-1.1.3.jar,'
                + 'fluent-hc-4.3.1.jar,'
                + 'httpclient-4.3.1.jar,'
                + 'httpclient-cache-4.3.1.jar,'
                + 'httpcore-4.3.jar,'
                + 'httpmime-4.3.1.jar" '
              + 'width="450" '
              + 'height="160" '
              + 'MAYSCRIPT >'
              + '<param name="ibex" value="' + currentPatient['IBEX'] + '">'
              + '<param name="losecs" value="' + docLosecs + '">'
              + '<param name="documentName" value="' + $("#desc_input").val() + '">'
              + '<param name="initialPageCount" value="' + docInitialPageCount + '">'
              + '<param name="url" value="' + window.location.host + '">'
              + '<param name="proto" value="' + window.location.protocol + '">'
              + '<param name="authToken" value="' + authToken + '">'
              + '<param name="driverType" value="' + $('#multipage_scanner_driver').val() + '">'
              + '<param name="dpi" value="' + $('#multipage_scanner_resolution').val() + '">'
              + '<param name="debug" value="' + $('#multipage_scanner_debug').val() + '">'
              + '</applet>';

  appletLaunchTimeoutLimit = setTimeout( function(){window.location.reload(true) }, 45000);
  $appletDiv.html(html);
  $("#scannerSeperator").show();
  toggleProgressIndicator(1);
}

function clearAppletLaunchTimeout() {
  clearTimeout(appletLaunchTimeoutLimit);
  appletLaunchTimeoutLimit = false;
  toggleProgressIndicator(0);
}

function closeScanClient() {
  if (appletLaunchTimeoutLimit != false) {
    clearAppletLaunchTimeout();
  }
  scanWasStarted = false;
  currentlyScanning = false;

  // Close the scanner applet.
  $('#PulseCheckScanner').html('');
  $("#scannerSeperator").hide();
  toggleProgressIndicator("0");

  // Enable file upload.
  enableTabsAndSubmits('uploadfile');
  enableTabsAndSubmits('browse_btn');
  enableTabsAndSubmits('upload_btn');

  // Enable all other elements marked with disabled_when_scanning property.
  $('[disabled_when_scanning]').prop('disabled', false);
  // Enable the doc name text field.
  $('#desc_input').prop('disabled', false);
}

// Event fired when scan starts.
function scanStarted() {
  scanWasStarted = true;

  // Disable drop down
  $('#select').prop('disabled', true);
  $('#newscan_btn').prop('disabled', true);

  // Disable doc name text field.
  $('#desc_input').prop('disabled', true);
  // Disable all other elements marked with disabled_when_scanning property.
  $('[disabled_when_scanning]').prop('disabled', true);

  // Disable file upload functionality.
  disableTabsAndSubmits('uploadfile');
  disableTabsAndSubmits('browse_btn');
  disableTabsAndSubmits('upload_btn');
}

function toggleProgressIndicator(toggle) {
  if (toggle == "1") {
    $("#scanningIndicator").show();
  } else {
    $("#scanningIndicator").hide();
  }
  
}

function reloadPage() {
  scanWasStarted = false;
  setTimeout( function(){window.location.reload(true) }, 1000);
}

function getDocumentName() {
  return $("#desc_input").val();
}

function appletAjaxRequest(options) {
  var defaults = {
    type    : "POST",
    url     : "ibex9w.ibx",
    dataType: 'json',
    async   : false,
    success : function (data) {},
    error   : function () {},
    data    : { p      : currentPatient['IBEX'],
                losecs : $("#doc_losecs").val()
              }
  };

  var request = {};

  $.extend(request, defaults, options);
  // Clear extended attributes from request.data for proper extending
  request.data = {};
  $.extend(request.data, defaults.data, options.data);
  
  $.ajax({
    type    : request.type,
    url     : request.url,
    dataType: request.dataType,
    data    : request.data,
    async   : request.async,
    success : request.success,
    error   : request.error
  });
}


function deletePages() {
  var postData = {
    method : 'deletePages',
    initialPageCount : $('#doc_initial_page_count').val()
  }

  var result = {
    error : "true"
  };

  appletAjaxRequest({
    'data' : postData,
    success : function(data) {
      result.error = "false";
    },
    error : function() {
      result.error = "true";
    }
  });

  return JSON.stringify(result);
}


// Save the last consecutive page that was successful and update the trx entry
function updatePageCountOnError(goodPage) {
  var postData = {
    method : 'keepPagesBelow',
    page : goodPage,
    initialPageCount : $('#doc_initial_page_count').val(),
    documentName : $('#desc_input').val()
  }

  var result = {
    error : "false"
  };

  appletAjaxRequest({
    'data' : postData,
    success: function(data){
      result.error = data.error;
      // TODO pass back data results to applet
    },
    error: function() {
      result.error = "true";
    }
  });

  return JSON.stringify(result);
}


function updatePageCount(documentName, numberOfPages) {
  var postData = {
    initialPageCount : $("#doc_initial_page_count").val(),
    numberOfPages : numberOfPages,
    documentName : documentName,
    method: 'trx'
  }

  var result = {
    error : "false"
  };

  appletAjaxRequest({
    data : postData,
    success : function(data) {
      result.trxStatus = data.trxStatus;
      result.error = data.error;
    },
    error : function() {
      result.trxStatus = "false";
      result.error = "true";
    }

  });
  return JSON.stringify(result);
}

function calculateLosecs() {
  var $losecs = $("#doc_losecs");

  if ($losecs.val() != "0") {
    return $losecs.val();
  }

  var postData = {
    method : 'newLosecs'
  };


  appletAjaxRequest({
    data: postData,
    success : function(data) {
      $losecs.val(data.losecs);
    },
    error : function() {
       $losecs.val(0);
    }
  });

  return $losecs.val();
}


// Begin functions for image viewer

var currentAngle = 0;
var ms_currentAngle = 0;

function LoadImage(src) {
  var $imageViewer = $('#imageViewer');
  $imageViewer.prop('src', src);
  $imageViewer.css('max-width', 1024);
  $imageViewer.css('max-height', 1024);
}

function GetMSInterval(degree) {
  if (degree == 0) {
    return 0;
  }
  if (degree == 90 || degree == -270) {
    return 1;
  }
  if (degree == 180 || degree == -180) {
    return 2;
  }
  if (degree == 270 || degree == -90) {
    return 3;
  }
}

function Rotate(direction) {
  var originAngle = 0;
  var maxAngle = 360;
  var rotationDegrees = 90;

  if (direction == 'R') {
    // Rotate in degrees for normal browsers.
    currentAngle += rotationDegrees;
    currentAngle = currentAngle >= maxAngle ? originAngle : currentAngle;
  }

  if (direction == 'L') {
    // Rotate in degrees for normal browsers.
    currentAngle -= rotationDegrees;
    currentAngle = currentAngle <= -maxAngle ? originAngle : currentAngle;
  }

  // Get quarter increment for IE.
  ms_currentAngle = GetMSInterval(currentAngle);

  UpdateImage();
}

function Reset() {
  currentAngle = 0;
  ms_currentAngle = GetMSInterval(currentAngle);
  UpdateImage();
}

function UpdateImage() {
  var $imageViewer = $('#imageViewer');
  $imageViewer.css({
    'transform': 'rotate(' + currentAngle + 'deg)',                                               // For CSS 3 compliant browsers.
    '-ms-transform': 'rotate(' + currentAngle + 'deg)',                                           // For IE browsers "close" to supporting CSS3, but not quite there.
    'filter': 'progid:DXImageTransform.Microsoft.BasicImage(rotation=' + ms_currentAngle + ')',   // For IE browser versions not yet supporting CSS 3.
    '-webkit-transform': 'rotate(' + currentAngle + 'deg)',                                       // Chrome, Safari
    '-moz-transform': 'rotate(' + currentAngle + 'deg)'                                           // Firefox
  });
}

// End functions for image viewer
