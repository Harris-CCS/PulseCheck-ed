jQuery(document).ready(function() {
  if (jQuery('span.restricted').length > 0) {
    var restrictedTitle = "Restricted to valid order sets";
    var unrestrictedTitle = "Order not restricted; ensure proper dose, route and schedule";
    jQuery('span.restricted').attr("title", restrictedTitle);
    jQuery('#medOrderForm')
      .on('click', 'span.restricted', function() {
        var $this = jQuery(this);
        $this.attr("title", unrestrictedTitle).removeClass('restricted').addClass('unrestricted').parent().siblings().filter('[name="dose_or_unit"]').show().end().filter('[name="dose_and_unit"]').hide();
        var row = $this.data('row');
        jQuery('#disp_gpt' + row).data("options").data_location = 'local';
        jQuery('#disp_rte' + row).data("options").data_location = 'local';
      })
      .on('click', 'span.unrestricted', function() {
        var $this = jQuery(this);
        $this.attr("title", restrictedTitle).removeClass('unrestricted').addClass('restricted').parent().siblings().filter('[name="dose_and_unit"]').show().end().filter('[name="dose_or_unit"]').hide();
        var row = $this.data('row');
        jQuery('#disp_gpt' + row).val('').data("options").data_location = 'remote';
        jQuery('#disp_rte' + row).val('').data("options").data_location = 'remote';

        var options = jQuery('#disp_gpt' + row).data("options");//we only really care about the row number
        clearFrequency(null, {}, options);
        clearRoute(null, {}, options);
        clearDoseUnit(null, {}, options);
      })
      .on('click.restricted', 'input[name^="gpn"]:checked', function() {
        var row = jQuery(this).data('row');
        validateOrder(row);
      })
      .on('change.restricted', 'input[name^="gpd"]', function() {
        var $this = jQuery(this);
        var row = $this.data('row');
        jQuery('#disp_gpd' + row).val($this.val() + ' ' + jQuery('#disp_gpu' + row).val());
      });
  }
});

function selectDoseUnit(event, ui, options) {
  var choice = ui.item;

  selectDose(event, ui, options);
  selectUnit(event, ui, options);
  return choice.doseUnits;
}

function clearDoseUnit(event, ui, options) {
  if (!ui.item) {
    var fakeItem = {item: {dose: '', unit: '', unitName: ''}};
    selectDose(event, fakeItem, options);
    selectUnit(event, fakeItem, options);
  }
}

function selectDose(event, ui, options) {
  var choice = ui.item;

  jQuery('#gpd' + options.extra_data.row).val(choice.dose).change();
}

function selectUnit(event, ui, options) {
  var choice = ui.item;

  var orderId = options.extra_data.row;//choice.orderId != undefined ? choice.orderId : jQuery(this).data('options').extra_data.row;
  jQuery('#gpu' + orderId).val(choice.unit);
  jQuery('#disp_gpu' + orderId).val(choice.unitName).change();
  jQuery('#disp_gpd' + orderId).val(jQuery('#gpd' + orderId).val() + ' ' + choice.unitName);
  return choice.unitName;
}

function selectFrequency(event, ui, options) {
  var choice = ui.item;

  jQuery('#gpt' + options.extra_data.row).val(choice.frequency);

  return choice.frequencyName;
}

function clearFrequency(event, ui, options) {
  if (!ui.item) {
    selectFrequency(event, {item: {frequency: ''}}, options);
  }
}

function getDoseRequest(request, options) {
  var extraData = options.extra_data;
  var freq = jQuery('#gpt' + extraData.row).val();
  var ndc = jQuery('#ndc' + extraData.row).val();
  return {age: extraData.age, frequency: freq, ndc: ndc};
}

function getFrequencyRequest(request, options) {
  var extraData = options.extra_data;
  var dose = jQuery('#gpd' + extraData.row).val();
  var unit = jQuery('#gpu' + extraData.row).val();
  var ndc = jQuery('#ndc' + extraData.row).val();
  return {age: extraData.age, dose: dose, unit: unit, ndc: ndc};
}

function getRouteRequest(request, options) {
  var extraData = options.extra_data;
  var ndc = jQuery('#ndc' + extraData.row).val();
  return {age: extraData.age, ndc: ndc};
}

function selectRoute(event, ui, options) {
  var choice = ui.item;
  jQuery('#rte' + options.extra_data.row).val(choice.route);
  jQuery('#disp_rte' + options.extra_data.row).val(choice.routeName).change();
  return choice.routeName;
}

function clearRoute(event, ui, options) {
  if (!ui.item) {
    selectRoute(event, {item: {route: ''}}, options);
  }
}

function validateOrder(rowId) {
  var vals = {
    dose: jQuery('#gpd' + rowId).val(),
    unit: jQuery('#gpu' + rowId).val(),
    frequency: jQuery('#gpt' + rowId).val(),
    route: jQuery('#rte' + rowId).val(),
    ndc: jQuery('#ndc' + rowId).val()
  };

  var ndc = vals.ndc;
  if (!ndc ||ndc == "ft") {
    jQuery('span.restricted[data-row="' + rowId + '"]').click().hide();
    return;
  }

  var params = [];
  jQuery.each(vals, function(k, v) {
    if (v) {
      params.push(k + '=' + v);
    }
  });

  // if we only have ndc (which won't happen too often in the real world), everything should be fine
  if (params.length == 1) {
    return;
  }

  jQuery.ajax({
    url: 'pcng/api/drugorder/valid?' + params.join('&'),
    dataType: 'json',
    success: function(isValid) {
      if (!isValid) {
        jQuery('span.restricted[data-row="' + rowId + '"]').click();
      }
    }
  });
}