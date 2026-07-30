loadJS('javascript/jquery-ui.1.9.2/jquery-ui.1.9.2.min.js');

// Method:  makeSortable
// Purpose: makes a table's rows sortable
// Params:  $tbody - a jQuery tbody object with rows that need to be sortable
//          params - parameters to override the defaults
//                   evenClass - the CSS class to apply to the even rows
//                   oddClass - the CSS class to apply to the odd rows
// Returns: none
function makeSortable($tbody, params) {
  if (!params) {
    params = {};
  }
  var settings = {
    evenClass: 'data_row0',
    oddClass: 'data_row1'
  };
  jQuery.extend(settings, params);

  $tbody
    .css('cursor','move')
    .sortable({
      placeholder: "highlight",
      axis: 'y',
      containment: jQuery('#fixed_content'),
      start: function (event, ui) {
        ui.placeholder
          .html("<td>&nbsp;</td>")//IE won't show empty rows, so we're making them non-empty
          .css('background-image','none');
      },
      update: function(event, ui) {
        $tbody.find('tr:even').removeClass(settings.oddClass).addClass(settings.evenClass);
        $tbody.find('tr:odd').removeClass(settings.evenClass).addClass(settings.oddClass);
        jQuery(ui.item).toggleClass('highlight').toggleClass('highlight',1500);
      }
    })
    .disableSelection();//don't let them select the text
}
