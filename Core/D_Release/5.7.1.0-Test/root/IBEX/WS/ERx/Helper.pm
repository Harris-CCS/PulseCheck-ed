## Package: IBEX::WS::ERx::Helper
##
## Purpose: Helper methods for e-Prescribing
##
## Methods: eligibility_check
##          search_pharmacy
##          _join_with_commas
##
## Tests:
package IBEX::WS::ERx::Helper;

## Method: eligibility_check
##
## Purpose: get a display and add appropriate javascript for checking
##          a patient's eligibility
##
## Parameters: 0: the page's IBEX::MasterPage object
##
## Returns: the html for the display of the eligibility
##
## Note: If the MasterPage object hasn't displayed, the routine
##       will add the display of the eligibility to the top of the
##       body
sub eligibility_check {
  my $MP = shift;
  my $return_display_string = shift;

  if ($MP->pat()->get_field('dob') =~ /\S/
      && $MP->pat()->get_field('gender') =~ /\S/
      && $MP->pat()->get_field('zip') =~ /^\d{5}/)
  {
    require IBEX::RenderObject::Element;
    my $elig_display = IBEX::RenderObject::Element->new('span', {
      'id' => 'demographics_update',
      'children' => [
        ['span', {
          'text' => 'e-Rx <span title="Pharmacy Benefit Manager">PBM</span>: ',
        }],
        ['a', {
          'id'    => 'erx_demo_link',
          'class' => 'link',
          'style' => 'padding-right:5px;',
        }],
        ['img', {
          'src' => 'rmi/images/progress_indicator.gif', ## set this as the source, even though it will be replaced
          'id' => 'demographics_indicator',
        }],
      ],
    });

    my $insurance = $MP->pat()->get_field('insurance');
    my $elig_js = "getEligibility('$insurance'); demoValidationMessage = '';";

    my $return_display = qq[<script>loadJS("/javascript/erx.js");loadJS("/javascript/erx/eligibility.js");queueOnload("$elig_js")</script>];
    ## If the display for the MasterPage already happened, print out the js code
    if ($return_display_string) {
      return $return_display;
    }
    elsif ($MP->called()) {
      print $return_display, $elig_display->get_html();
    }
    else {
      $MP->javascript({'/javascript/erx.js' => 'load', '/javascript/erx/eligibility.js' => 'load'});
      $MP->onload($elig_js);
      $MP->body_top($elig_display);
    }
  }
  else {
    my $gender_system = $MP->org()->preferences()->{ 'prefs' }->{ IBEX::SitePreferences::ORG_PREFERENCES() }->{ 'gender_system' };
    my $gender_system_text = IBEX::SitePreferences::GENDER_SYSTEM_TABLE()->{$gender_system};

    my $missing_fields_message = 'e-Rx <span title="Pharmacy Benefit Manager">PBM</span>: ';
    my @missing_fields;
    push @missing_fields, 'DOB' unless $MP->pat()->get_field('dob') =~ /\S/;
    push @missing_fields, $gender_system_text unless $MP->pat()->get_field('gender') =~ /\S/;
    push @missing_fields, (@missing_fields ? 'valid ' : 'Valid ') . $MP->org()->get_field('ziplabel') unless $MP->pat()->get_field('zip') =~ /^\d{5}/;
    my $demographics_message = _join_with_commas(@missing_fields) . ' '
                               . (@missing_fields > 1 ? 'are' : 'is')
                               . ' required for e-Prescribing.';
    my $demo_JS = qq[demoValidationMessage = '$demographics_message';markAllUnknown();];
    $missing_fields_message .= _join_with_commas(@missing_fields);
    $missing_fields_message .= ' ' . (@missing_fields > 1 ? 'are' : 'is')
                               . ' required for e-Rx';
    $missing_fields_message .= ' <img src="/rmi/images/unable_to_check.png">';

    my $return_display = qq[<script src="/javascript/erx/eligibility.js"></script><script>loadJS("/javascript/erx.js");$demo_JS</script>] .
            $missing_fields_message;
    if ($return_display_string) {
      return $return_display;
    }
    elsif ($MP->called()) {
      print $return_display;
    }
    else {
      $MP->javascript({'/javascript/erx.js' => 'load', '/javascript/erx/eligibility.js' => 'load'});
      $MP->onload($demo_JS);
      $MP->body_top($missing_fields_message);
    }
  }

  return;
}

## Method: search_pharmacy
##
## Purpose: get a display and add appropriate javascript for searching
##          for a patient's pharmacy
##
## Parameters: 0: the page's IBEX::MasterPage object
##             1: the rcopia ID for a pharmacy
##
## Returns: the html for the display of the patient's pharmacy
##
## Note: If the MasterPage object hasn't displayed, the routine
##       will add the javascript to find the name of the patient's pharmacy
##       to the body
sub search_pharmacy {
  my $MP = shift;
  my $rcopia_id = shift;

  require IBEX::RenderObject::Element;
  my $search_display = IBEX::RenderObject::Element->new('div', {
    'class' => 'display-only form-control',
    'children' => [
      ['span', {
        'onclick' => 'popupPharmacySearch();',
        'class' => 'link',
        'text' => 'Search',
      }],
      ['br'],
      ['div', {
        'id' => 'current_pharm',
        'text' => $rcopia_id,
        'style' => 'padding-right:5px',
      }],
      ['input', {
        'type' => 'hidden',
        'value' => $rcopia_id,
        'id' => 'pharm_val',
        'name' => 'pharm_val',
      }],
    ],
  });

  ## If the display for the MasterPage already happened, print out the js code
  if ($MP->called()) {
    if ($rcopia_id) {
      $search_display->add_children(
        ['script', {
          'src' => '/javascript/erx.js',
          'type' => 'text/javascript',
        }],
        ['script', {
          'src' => '/javascript/erx/pharmacy.js',
          'type' => 'text/javascript',
        }],
        ['script', {
          'type' => 'text/javascript',
          'text' => "setTimeout(function(){loadPharmacy('$rcopia_id');}, 100);",
        }]
      );
    }
    else {
      $search_display->append_child('script', {'text' => 'loadJS("/javascript/erx.js");loadJS("/javascript/erx/pharmacy.js");'});
    }
  }
  else {
    $MP->javascript({'/javascript/erx.js' => 'load', '/javascript/erx/pharmacy.js' => 'load'});
    if ($rcopia_id) {
      $MP->onload("loadPharmacy('$rcopia_id')");
    }
  }

  return $search_display;
}

## Method: _join_with_commas
##
## Purpose: join a list of items with commas and the word "and" before the
##          last and penultimate items
##
## Parameters: list of items to join
##
## Returns: a string with the joined items
sub _join_with_commas {
  return ''    if @_ == 0;
  return $_[0] if @_ == 1;
  my $last = pop @_;
  $rest = join ', ', @_;
  return "$rest and $last";
}

1;
