
function updateDrugHistory(page_type,drug_count) {
  // we possibly didn't register the patient with DrFirst, so we'll
  // have to send the patient, if we didn't
  if ( /\S/.test( currentPatient['RCOPIA'] ) ) {
    _updateDrugHistoryRequest(page_type,drug_count);
  }
  else {
    sendPatient(function(){_updateDrugHistoryRequest(page_type,drug_count)});
  }
}

function _updateDrugHistoryRequest(page_type,drug_count) {
  sendRequest('ibex0a.ibx?p=' + currentPatient['IBEX'] + '&command=update_drug_history', {
    handler: function(data) { handleDrugHistoryData(data,page_type,drug_count) },
    type: 'json'
  });
}

function handleDrugHistoryData(history,page_type,drug_count) {
  var $indicator = jQuery('#update_drug_history_indicator');
  if (history.Status == 'ok') {
    var exists = [];
    var use    = [];
    var show   = 0;
    if ( history.MedicationList.Number > 0 ) {
      for ( var sel=0; sel < history.MedicationList.Number; sel++ ) {
        var med  = history.MedicationList.Medication[sel];
        var drug = med.Sig.Drug;
        med.use_name = drug.SourceDrugDescription;
        if ( ! med.use_name ) {
          med.use_name = drug.GenericName;
        }
        med.sort_name = med.use_name.toLowerCase();
        med.use_date = med.FillDate.substr(6,4) + med.FillDate.substr(0,2) + med.FillDate.substr(3,2);
        if ( page_type == 'RX' ) {
          show++;
          use[sel] = med;
        } else {
          var drug = med.Sig.Drug;
          if ( page_type == 'CM' ) {
            if ( exists[drug.SourceNDCID] == undefined ) {
              exists[drug.SourceNDCID] = 1;
              use[show] = med;
              show++;
            } else {
              // keep the most recent based on fill date
              for ( var check = 0; check < show; check++ ) {
                if ( use[check].Sig.Drug.SourceNDCID == drug.SourceNDCID ) {
                  if ( use[check].use_date < med.use_date ) {
                     use[check] = med;
                  }
                }
              }
            }
          }
        }
      }
    }

    use.sort(
      function(a,b){
        return b.use_date - a.use_date
      }
    );
    if ( page_type != 'RX' ) {
      use.sort(
        function(a,b){
          if ( a.sort_name < b.sort_name ) return -1;
          if ( a.sort_name == b.sort_name ) return 0;
          return 1;
        }
    );

    }

    $indicator
      .before('<span style="padding-right:5px;">' + show + ' to show</span>')
      .attr('src', "/rmi/images/drc_passed.png");
      
    // insert the most recent entry for each medication
    var row_sel = 0;
    var colspan;
    var not_applicable_field;
    if (history.gothie == 'Y') {
      colspan = 1;
      not_applicable_field = '<td class="grid_bordered centered">&nbsp;</td>';
    }
    else {
      colspan = 2;
      not_applicable_field = '';
    }
    for (sel = 0; sel < show; sel++) {
      if (page_type == 'CM') {
        addRowCM(drug_count + sel, row_sel, use[sel], colspan, not_applicable_field);
      } else if (page_type == 'RX') {
        addRowRx(row_sel, use[sel]);
      }
      if (row_sel == 0) {
        row_sel = 1;
      } else {
        row_sel = 0;
      }
    }
    var $erxEntry = jQuery('#erx_entry');
    if (page_type == 'RX') {
      jQuery( '<tr class="grid_header"><th colspan="7">Certain information may not be available or accurate. Independently verify medication history.</th></tr>' ).appendTo($erxEntry);
    }
    jQuery('#erx_progress_row').hide();
  }
  else {
    var error = 'No response from server';
    if ( history.Status == 'error' ) {
      error = history.Error.Text;
    }
    $indicator
      .before('<span style="padding-right:5px;">' + error + '</span>')
      .attr('src', '/rmi/images/unable_to_check.png');
  }
}

function addRowRx( row, med ) {
  var $erxEntry = jQuery('#erx_entry');
  var sig  = med.Sig
  var drug = sig.Drug;
  
  var newList = [];
  if ( med.DataSource.length > 0 ) newList.push( 'e-Rx Source: ' + med.DataSource );
  if ( sig.PatientNotes.length > 0 ) newList.push( 'Notes: ' + sig.PatientNotes );
  var title_info;
  if ( newList.length > 0 ) {
    title_info = ' title="' + newList.join("\n") + '"';
  }
  
  var name = med.use_name;
   jQuery( '<tr class="data_row' + row + '"' + title_info + '>'
        + '<td class="grid_bordered hand link" title="More Information" onclick="showMedDetails(' + med.id +')"><span class="nowrap">' + htmlEncode( name ) + '</span></td>'
        + '<td class="grid_bordered">' + sig.Dose + '&nbsp;' + sig.DoseUnit  + '</td>'
        + '<td class="grid_bordered">' + htmlEncode( sig.DoseTiming ) + '&nbsp;</td>'
        + '<td class="grid_bordered">' + htmlEncode( sig.Quantity ) + '&nbsp;' + htmlEncode( sig.QuantityUnit ) + '</td>'
        + '<td class="grid_bordered">' + htmlEncode( sig.Refill ) + '&nbsp;</td>' + '</td>'
        + '<td class="grid_bordered">' + htmlEncode( sig.SubstitutionAllowed ) + '&nbsp;</td>' + '</td>'
        + '<td class="grid_bordered">' + med.FillDate + '&nbsp;</td>'
        + '</tr>' ).appendTo($erxEntry);
  jQuery('#erx_progress_row').hide();
}

var name_done = [];
function addRowCM(sel, row, med, colspan, not_applicable_field) {
  var $erxEntry = jQuery('#erx_entry');
  var sig  = med.Sig
  var drug = sig.Drug;
  
  var name = med.use_name;
  if ( name_done[name] == 1 ) {
    return;
  }
  name_done[name] = 1;
  
  var selector = 'No Formulation';
  if ( med.noSelect == 'Y' ) {
    selector = '';
  } else   if ( med.seeAbove == 1 ) {
    selector = 'See Above';
  } else if ( med.plRequired == 1 ) {
    selector = 'Only Pick List entries are allowed';
  } else if ( med.noForm == 'N' ) {
    selector = '<input type="checkbox" name="sel|' + sel + '"'
             + ' value="|0|0|0|' + med.drugID + '|' + name + '||e-Rx|alg||"' + ' onclick="changeStateCheckbox(this)">';
  }
  
  var icon = '';
  if ( med.plIcon ) {
    icon = '&nbsp;<img class="icon" src="/rmi/images/pick_list.gif" title="This drug is on the Pick List">';
  }

  var comments = sig.Comments;
  if ( comments && sig.PatientNotes ) {
    comments = comments + " / ";
  }
  if ( sig.PatientNotes ) {
    comments = comments + sig.PatientNotes;
  }
  if ( comments && sig.OtherNotes ) {
    comments = comments + " / ";
  }
  if ( sig.PatientNotes ) {
    comments = comments + sig.OtherNotes;
  }
  
  var primarySource = med.DataSource.split(" - ");
  var dataSourceTitle;
  if ( med.DataSource ) {
    dataSourceTitle = ' title="e-Rx Source: ' + med.DataSource + '"';
  }
  
  if ( med.seeAbove == 1 || med.formID == 0 || med.plRequired || med.noSelect == 'Y') {
    jQuery( '<tr onmouseover="highlightRow(this)" class="data_row' + row + '">'
          + '<input type="hidden" name="ndc|' + sel + '" value="' + drug.ndc + '">'
          + '<td class="grid_bordered centered" colspan=' + colspan + '>' + selector + '</td>' + not_applicable_field
          + '<td class="grid_bordered">&nbsp;</td>'
          + '<td class="grid_bordered centered"' + dataSourceTitle + '>' + primarySource[0] + '</td>'
          + '<td class="grid_bordered"><a href="#" title="More Information" onclick="showMedDetails(' + med.id +')">'
          + '<span class="nowrap">' + htmlEncode( name ) + '</span></a>' + icon + '</td>'

          + '<td class="grid_bordered">' + sig.Dose + '&nbsp;</td>'
          
          + '<td class="grid_bordered">' + sig.DoseUnit + '&nbsp;</td>'
          + ' <input type="hidden" name="unit|' + sel + '" id="unit|' + sel + '" value="' + sig.DoseUnit + '">'
          + '</td>'
          
          + '<td class="grid_bordered">' + htmlEncode( sig.Route ) + '&nbsp;</td>'
          + ' <input type="hidden" name="route|' + sel + '" id="route|' + sel + '" value="' + sig.Route + '">'
          + '</td>'
          
          + '<td class="grid_bordered">' + htmlEncode( sig.DoseTiming ) + '&nbsp;</td>'
          + ' <input type="hidden" name="sched|' + sel + '" id="sched|' + sel + '" value="' + sig.DoseTiming + '">'
          + '</td>'

          + '<td class="grid_bordered nowrap">' + med.FillDate + '&nbsp;</td>'
          + '<td class="grid_bordered">&nbsp;</td>'
          
          + '<td class="grid_bordered">' + htmlEncode( comments )
          + ' <input type="hidden" name="cmt|' + sel + '" id="cmt|' + sel + '" value="' + comments + '">'
          + '</td>'
          
          + '</tr>' ).appendTo($erxEntry);
  
  } else {
    jQuery( '<tr onmouseover="highlightRow(this)" class="data_row' + row + '">'
          + '<input type="hidden" name="ndc|' + sel + '" value="' + drug.ndc + '">'
          + '<td class="grid_bordered centered" colspan=' + colspan + '>' + selector + '</td>' + not_applicable_field
          + '<td class="grid_bordered">&nbsp;</td>'
          + '<td class="grid_bordered centered"' + dataSourceTitle + '">' + primarySource[0] + '</td>'
          + '<td class="grid_bordered"><a href="#" title="More Information" onclick="showMedDetails(' + med.id +')">'
          + '<span class="nowrap">'
            + htmlEncode(name) + '</span></a>'
            + icon + '</td>'
          + '<td class="grid_bordered centered">'
          + '<input type="text" name="dose|' + sel + '" value="' + sig.Dose + '" size=3 maxlength=8 onkeyup="doCheck(' + "'" + sel + "'" + ')">'
          + '</td>'
          
          + '<td class="grid_bordered centered">'
          + ' <span class="super_search" onclick="showOptions(' + "'unit|" + sel + "|disp'" + ')">'
          + ' <input type="text" value="' + sig.DoseUnit + '" id="unit|' + sel + '|disp" name="unit|' + sel + '|disp" size="9" onfocus="InitQueryCode(this.name,unit_list,null,' + "'" + 'unit|' + sel + "'" + ',changeFunc,true)">'
          + ' </span>'
          + ' <input type="hidden" name="unit|' + sel + '" id="unit|' + sel + '" value="' + sig.DoseUnit + '">'
          + '</td>'
          
          + '<td class="grid_bordered centered">'
          + ' <span class="super_search" onclick="showOptions(' + "'route|" + sel + "|disp'" + ')">'
          + ' <input type="text" value="' + sig.Route + '" id="route|' + sel + '|disp" name="route|' + sel + '|disp" size="9" onfocus="InitQueryCode(this.name,route_list,null,' + "'" + 'route|' + sel + "'" + ',changeFunc,true)">'
          + ' </span>'
          + ' <input type="hidden" name="route|' + sel + '" id="route|' + sel + '" value="' + sig.Route + '">'
          + '</td>'
          
          + '<td class="grid_bordered centered">'
          + ' <span class="super_search" onclick="showOptions(' + "'sched|" + sel + "|disp'" + ')">'
          + ' <input type="text" value="' + sig.DoseTiming + '" id="sched|' + sel + '|disp" name="sched|' + sel + '|disp" size="17" onfocus="InitQueryCode(this.name,sched_list,null,' + "'" + 'sched|' + sel + "'" + ',changeFunc,true)">'
          + ' </span>'
          + ' <input type="hidden" name="sched|' + sel + '" id="sched|' + sel + '" value="' + sig.DoseTiming + '">'
          + '</td>'

          + '<td class="grid_bordered nowrap">' + med.FillDate + '&nbsp;</td>'
          
          + '<td class="grid_bordered l">'
          + '<input type="text" id="taken|' + sel + '" name="taken|' + sel + '" size="9" maxlength="20">'
          + '</td>'
          
          + '<td class="grid_bordered">'
          + '<input type="text" name="cmt|' + sel + '" value="' + comments + '" size="50" maxlength="100" onkeyup="doCheck(' + "'" + sel + "'" + ')">'
          + '</td>'
        
          + '</tr>' ).appendTo($erxEntry);
  }
  jQuery('#erx_progress_row').hide();    
}

function showMedDetails(medId) {
  if (typeof popup == 'undefined') {
    loadJS('javascript/popup_iframe.js');
  } 
  
  var url = 'ibex0g.ibx?id=' + medId;
  popup({
    animated : true,
    url  : url,
    size : POPUP_MINIMUM
  });
}