function getSearchPath(options) {
  var opt = jQuery('input[type="radio"]:checked').val();
  options.presentation_keys = [{template: 'text', item: 'value'}];
  options.presentation_type = 'autocomplete.default-template';

  if ( opt == "medispan_drug" ) {
    return '/Services/Drug/Search.svc/getMedications';
  }
  
  var path = '/pcng/api/drugs';
  if (opt == "combo") {
    path += '/combo';
    options.presentation_keys = [{template: 'text', item: 'drug'}, {template: 'description', item: 'comboInfo'}];
    options.presentation_type = 'autocomplete.list-with-description-list-template';
  }
  else if (opt == "bc_id") {
    path += '/bc_id';
    options.presentation_keys = [{template: 'text', item: 'barcode'}, {template: 'description', item: 'drug'}];
    options.presentation_type = 'autocomplete.list-with-description-bold-template';
  }
  else if (opt == "bc_name") {
    path += '/bc_name';
    options.presentation_keys = [{template: 'text', item: 'drug'}, {template: 'description', item: 'barcode'}];
    options.presentation_type = 'autocomplete.list-with-description-bold-template';
  }
  return path;
}

function selectSearchDrug(event, ui) {
  var opt = jQuery('input[type="radio"]:checked').val();
  var admin = $("#a").val();
  var url = "ibex4v.ibx?a=" + admin + "&search_opt=";
  var display;
  if (opt == "bc_id") {
    url += "bc_id&bc=" + ui.item.barcode;
    display = ui.item.barcode;
  }
  else if (opt == "bc_name") {
    url += "bc_name&bc=" + ui.item.barcode;
    display = ui.item.drug;
  }
  else if (opt == "combo") {
    url += "combo&combo_id=" + ui.item.combo;
    display = ui.item.drug;
  }
  else {
    url += "drug&brand=" + escape(ui.item.key).replace('+', '%2B');
    display = ui.item.value;
  }
  window.location.href = url;
  return display;
}