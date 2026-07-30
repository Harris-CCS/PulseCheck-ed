var SEARCH_POPUP_ID = 'pharm_search_popup';

jQuery(document).ready(function() {
  loadCSS('/stylesheet/erx.css');
  jQuery('#pharmacy_search_form').submit(function(event) {
    event.preventDefault();
    searchPharmacy(this.id);
  });
  jQuery('#current_pharm')
    .on('mouseleave', 'img', inactivateMap)
    .on('mouseenter', 'img', activateMap);
  getFavoritePharmacies();
});

function getFavoritePharmacies() {
  var $favorite_pharm_header = jQuery('#favorite_pharm_header');
  var $table = jQuery('#favorite_pharm_results');
  jQuery.ajax({
    url: 'pharmacy.ibx?command=get_favorite_pharmacies'
  })
  .done(function(data) {
    if (data.length > 0) {
      $favorite_pharm_header.show();
      $table.show();
      jQuery.each(data, function(i, pharmInfo) {
        var $nameTd = jQuery('<td id="' + pharmInfo.RcopiaID + '" class="nowrap grid hand link"></td>')
          .data('pharmInfo', pharmInfo)
          .text(pharmInfo.Name);

        if (pharmInfo.CanReceiveControlledSubstance == 'y') {
          $nameTd.append('<img src="../rmi/images/epcs_indicator.gif" title="Controlled Substances" class="epcs_indicator" />');
        }

        jQuery('<tr>')
        .append($nameTd)
        .append(
          '<td class="nowrap grid">' + (pharmInfo.Address1 || '') + '</td>' +
          '<td class="nowrap grid">' + _makeMapLink(pharmInfo) + (pharmInfo.CrossStreet || '') + '</td>' +
          '<td class="nowrap grid">' + (pharmInfo.City || '') + '</td>' +
          '<td class="nowrap grid">' + (pharmInfo.State || '') + '</td>' +
          '<td class="nowrap grid">' + (pharmInfo.Zip || '') + '</td>' +
          '<td class="nowrap grid">' + _getPharmacyTypes(pharmInfo) + '</td>' +
          '<td class="nowrap grid">' + (pharmInfo.Phone || '') + '</td>' +
          '<td class="nowrap grid">' + (pharmInfo.Fax || '') + '</td>')
        .appendTo($table);
      });
      $table.find('tr:even').addClass('data_row0');
      $table.on('click', 'td.link', function() {
          var pharmInfo = jQuery(this).data('pharmInfo');
          parent.jQuery('#' + SEARCH_POPUP_ID, parent.document).trigger('selected', [pharmInfo]);
        })
        .on('mouseenter mouseleave', 'tr', function() {
          jQuery(this).toggleClass('urgency_highlight');
        });
    }
    parent.jQuery('#' + SEARCH_POPUP_ID, parent.document).trigger('displayable');
  });
}

function searchPharmacy(formId) {
  var $form = jQuery('#' + formId);
  var $btn = $form.find('input:submit').prop('disabled', true);
  var hasData = false;
  $form.find(":text, select").each(function() {
    var $this = jQuery(this);
    if ($this.val() != "") {
      if (this.type == "button" || (this.type == "checkbox" && !$this.prop('checked'))) {
        return true;
      }
      hasData = true;
      return;
    }
  });
  if (hasData) {
    var $resultsList = jQuery('#pharm_results').empty();
    sendRequest('ibex0a.ibx?command=search_pharmacy&' + $form.serialize(), {
      handler: function(data) {
        addSearchResults(data);
        $btn.prop('disabled', false);
      },
      type: 'json'
    });
  }
  else {
    var txt = jQuery('input[name="mail_order"]').is(':checked') ? 'a name' : 'search criteria';
    alert('Please enter ' + txt + '.');
    $btn.prop('disabled', false);
  }
}

function popupPharmacySearch() {
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  }

  var searchPopup = popup({
    animated : true,
    url  : 'ibex0c.ibx',
    id   : SEARCH_POPUP_ID,
    size : POPUP_MINIMUM,
    display: 'none'
  });

  jQuery(searchPopup).on({
    selected: function(event, pharmInfo) {
      jQuery('#current_pharm')
        .html(_makePharmacyDisplay(pharmInfo) + ' ' + _makeMapLink(pharmInfo) + '<br>' + _makePharmacyAddress(pharmInfo))
        .addClass('super-search-selected')
        .css('padding-right', '10px');
      jQuery('#pharm_val').val(pharmInfo.RcopiaID);
      jQuery('#epcs_pharm').val(pharmInfo.CanReceiveControlledSubstance);
      jQuery('input[name="send_to"][value="erx"]').click();//for Rx, choose the pharmacy radio
      jQuery('body').trigger( 'pharmacy_initEpcsDrugPermissions', [pharmInfo.RcopiaID, pharmInfo.CanReceiveControlledSubstance] );
      this.close();
      jQuery(this).remove();
    },
    needResize: function() {
      this.resize();
    },
    displayable: function() {
      this.changeDisplay('inline');
      this.reposition();
    }
  });
}

function addSearchResults(data) {
  var pharmList = data.PharmacyList;
  var $resultsList = jQuery('#pharm_results');

  if ( data.Status == 'ok' ) {
    if (pharmList && pharmList.count > 0)  {
      $resultsList
        .on('click', 'td.link', function() {
          var pharmInfo = jQuery(this).data('pharmInfo');
          parent.jQuery('#' + SEARCH_POPUP_ID, parent.document).trigger('selected', [pharmInfo]);
        })
        .on('mouseenter mouseleave', 'tr', function() {
          jQuery(this).toggleClass('urgency_highlight');
        })
        .on('mouseleave', 'img', inactivateMap)
        .on('mouseenter', 'img', activateMap)
        .append('<tr><th>Pharmacy</th><th>Address</th><th>Location</th><th>City</th><th>State</th><th>Type</th><th>Phone</th></tr>');

      for (var i = 0; i < pharmList.count; i++) {
        var pharmInfo = pharmList.Pharmacy[i];
        var $nameTd = jQuery('<td id="' + pharmInfo.RcopiaID + '" class="nowrap grid hand link"></td>')
          .data('pharmInfo', pharmInfo)
          .text(pharmInfo.Name);

        if (pharmInfo.CanReceiveControlledSubstance == 'y') {
          $nameTd.append('<img src="../rmi/images/epcs_indicator.gif" title="Controlled Substances" class="epcs_indicator" />');
        }

        jQuery('<tr>')
          .append($nameTd)
          .append('<td class="nowrap grid">' + (pharmInfo.Address1 || '') + '</td>' +
                  '<td class="nowrap grid">' +
                    _makeMapLink(pharmInfo) +
                    (pharmInfo.CrossStreet || '') +
                  '</td>' +
                  '<td class="nowrap grid">' + (pharmInfo.City || '') + '</td>' +
                  '<td class="nowrap grid">' + (pharmInfo.State || '') + '</td>' +
                  '<td class="nowrap grid">' + _getPharmacyTypes(pharmInfo) + '</td>' +
                  '<td class="nowrap grid">' + (pharmInfo.Phone || '') +'</td>')
          .appendTo($resultsList);
      }
    }
    else {
      $resultsList.append('<tr><td class="required_field">No pharmacy found</td></tr>');
    }
  } else {
    var error = 'Pharmacy search is not available; please contact support.';
    if ( data.Status == 'error' ) {
      error = data.Error.Text;
    }
    $resultsList.append('<tr><td class="required_field">' + error + '</td></tr>');
  }

  $resultsList
    .show()
    .find('tr:even')
      .addClass('data_row0');
  parent.jQuery('#' + SEARCH_POPUP_ID, parent.document).trigger('needResize');
}

var pharmacyDisplay = {};
function loadPharmacy(rcopiaId) {
  if (!pharmacyDisplay[rcopiaId]) {
    var currPharm = jQuery('#current_pharm');
    if (!currPharm.length)
      currPharm = jQuery("span[name='pharm" + rcopiaId + "']");

    sendRequest('ibex0a.ibx?command=search_pharmacy&rcopia=' + rcopiaId, {
      type: 'json',
      handler: function(data) {
        if (data.Status != 'ok') {
          var error = 'Pharmacy search is not available; please contact support';
          if ( data.Status == 'error' ) {
            error = data.Error.Text;
          }
          currPharm.text(error);
          jQuery('#epcs_pharm').val('n');
          return;
        }
        var pharmList = data.PharmacyList;
        if (pharmList && pharmList.count > 0)  {
          //we should just get one result, so we'll use the first
          var pharmHtml = _makePharmacyDisplay(pharmList.Pharmacy[0]) + ' ' + _makeMapLink(pharmList.Pharmacy[0]) + '<br>' + _makePharmacyAddress(pharmList.Pharmacy[0]);
          pharmacyDisplay[rcopiaId] = pharmHtml;
          currPharm.html(pharmHtml);
          jQuery('#epcs_pharm').val(pharmList.Pharmacy[0].CanReceiveControlledSubstance);
        }
      }
    });
  }
}

function loadAllPharmacies() {
  var allPharms = {};
  jQuery("span[name^='pharm']").each(function() {
    var rcopiaId = jQuery(this).data('pharmacy');
    allPharms[rcopiaId] = true;
  });
  for (var r in allPharms) {
    loadPharmacy(r);
  }
}

function _makePharmacyDisplay(pharmInfo) {
  var display = pharmInfo.Name + ', ' + pharmInfo.City;
  if (pharmInfo.CrossStreet) {
    display += ' (' + pharmInfo.CrossStreet + ')';
  }
  if (pharmInfo.CanReceiveControlledSubstance == 'y') {
    display += '<img src="../rmi/images/epcs_indicator.gif" title="Controlled Substances" class="epcs_indicator" />';
  }
  return display;
}

function _makePharmacyAddress(pharmInfo) {
  var addressDisp = [pharmInfo.Address1];
  if (pharmInfo.Address2) {
    addressDisp.push(pharmInfo.Address2);
  }
  addressDisp.push(pharmInfo.City + ', ' + pharmInfo.State, pharmInfo.Phone);
  return addressDisp.join("<br>");
}

function _getPharmacyTypes(pharmInfo) {
  var types = [];
  if (pharmInfo.Retail == "y") {
    types.push('Retail');
  }
  if (pharmInfo.Is24Hour == "y") {
    types.push('24 Hour');
  }
  if (pharmInfo.MailOrder == "y") {
    types.push('Mail Order');
  }
  if (pharmInfo.LongTermCare == "y") {
    types.push('Long Term Care');
  }
  if (pharmInfo.Specialty == "y") {
    types.push('Specialty');
  }
  return types.join('<br>');
}

function _makeMapLink(pharmInfo) {
  var mapLink = '';
  if (pharmInfo.Address1) {
    mapLink = '<a style="padding-right:5px;" title="View Map" href="http://maps.google.com/maps?q=' +
              encodeURIComponent(pharmInfo.Address1 + ',' + pharmInfo.City + ',' + pharmInfo.State) +
              '" target="_blank">' +
              '<img style="border:none;vertical-align:middle" src="/rmi/images/pin_inactive.png"></a>';
  }
  return mapLink;
}

function activateMap() {
  var $this = jQuery(this);
  var imgSrc = $this.attr("src");
  imgSrc = imgSrc.replace(/_inactive\.png$/ig,".png");
  $this.attr("src", imgSrc);
}

function inactivateMap() {
  var $this = jQuery(this);
  var imgSrc = $this.attr("src");
  //handle the image src changing too quickly and not getting updated to remove the _inactive
  imgSrc = imgSrc.replace(/_inactive/, "").replace(/\.png$/ig,"_inactive.png");
  $this.attr("src", imgSrc);
}
