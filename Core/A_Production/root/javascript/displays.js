function collapse($label, sectionIds) {
  var ids = sectionIds.replace(/,/g, ',#');//handle a comma-delimited list of element ids
  jQuery('#' + ids).toggle();
  if ($label.hasClass('collapsed')) {
    $label.removeClass('collapsed').addClass('expanded');
  }
  else if ($label.hasClass('expanded')) {
    $label.removeClass('expanded').addClass('collapsed');
  }
  else if ($label.hasClass('collapsed-all')) {
    $label.removeClass('collapsed-all').addClass('expanded-all');
  }
  else if ($label.hasClass('expanded-all')) {
    $label.removeClass('expanded-all').addClass('collapsed-all');
  }
}