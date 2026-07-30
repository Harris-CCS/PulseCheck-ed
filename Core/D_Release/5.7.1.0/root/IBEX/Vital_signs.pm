use strict;
# Package: IBEX::Vital_signs
#
# Purpose: The package creates the code to render the vital signs on a page.
#          It includes the creating of the JavaScript which checks for
#          required fields and the attributes for vital signs.
#
# Methods: new
#          add_validation_javascript
#          delete_vs_entry
#          generate_vs_data_range_hash
#          get_type_order
#          get_att_html
#          get_html
#          get_label
#          get_numeric_only
#          get_show_req
#          render_vs_fields
#          vitals_order
#          get_vs_range_for_age
#          _get_date_info
#          _setup_vitals_info
#
# Tests: IBEX_Vital_signs.t

package IBEX::Vital_signs;

use IBEX::DB;
use IBEX::OrgOptions;
use IBEX::Time;

use constant {
  BP                => 'bp',
  PULSE             => 'pulse',
  MAP               => 'map',
  RESP              => 'resp',
  TEMP              => 'temp',
  PAIN              => 'pain',
  O2_SAT            => 'o2_sat',
  ET_CO2            => 'et_co2',
  STRUCT_TIME       => 'struct_time',
  BP_LABEL          => 'BP',
  MAP_LABEL         => 'MAP',
  PULSE_LABEL       => 'PULSE',
  RESP_LABEL        => 'RESP',
  TEMP_LABEL        => 'TEMP',
  PAIN_LABEL        => 'PAIN',
  O2_SAT_LABEL      => 'O2 SAT',
  ET_CO2_LABEL      => 'ET_CO2',
  STRUCT_TIME_LABEL => 'TIME',

  VS_AGE_GROUP_INDEX =>  0,
  WEIGHT_NORMAL_LOW  => 30,
  WEIGHT_NORMAL_HIGH => 31,
};


use constant {
  ATTRIBUTE_TYPE => {
    BP()     => 'bp',
    PULSE()  => 'pulse',
    RESP()   => 'resp',
    TEMP()   => 'temp',
    PAIN()   => 'pain',
    O2_SAT() => 'o2_sat',
  },

  VITAL_KEYS => {
    BP()          => 1,
    PULSE()       => 1,
    RESP()        => 1,
    TEMP()        => 1,
    PAIN()        => 1,
    O2_SAT()      => 1,
    STRUCT_TIME() => 1,
  },
};

###############################################################################
##
##  Subname: new
##
##  Input: $class - class
##         $vscs  - code share site id (default site id is 1)
##         $template - 1 = is to be added to a template, 0 = is to be added to
##                     a non-template
##         $previous - hash reference containing the previous values for vitals
##                     used on the triage screen when triaging an ADT patient.
##                     keys -
##                       vssys   -> bp sys,
##                       vsdia   -> bp dia,
##                       vspulse -> pulse,
##                       vsresp  -> resp,
##                       vstemp  -> temp,
##                       vspain  -> pain,
##                       vso2    -> o2 sat,
##                       wwo2    -> o2 sat on
##
##  Return: reference to the object
##
##  Description: Creates a Vital_signs object with the site member initialized.
##
##############################################################################
sub new {
  my $class    = shift;
  my $vscs     = shift;
  my $template = shift;
  my $previous = shift;
  my $flowsheet = shift;

  my $self = bless {}, $class;
  $self->{ 'site'} = $IBEX::AUTH::USER_SITE || 1;
  $self->{ 'vscs' } = $vscs =~ /^\d+$/ && $vscs > 0 ? $vscs : 1;
  $self->{ 'db' } = IBEX::DB->allocate();

  ## Needed in order to customize the ordering of the vital signs when using
  ## a template.
  $self->{ 'template' } = $template;

  $self->{ 'previous' } = $previous;

  $self->{ 'flowsheet' } = $flowsheet;

  ## Set flag whether the vital is to be displayed and set flag whether the
  ## vital is to be required. Must be called after setting the template member.
  $self->_setup_vitals_info();

  return $self;
}


##############################################################################
##
## Subname: add_validation_javascript
##
## Input: $self - reference to the object
##
## Return: The code for a JavaScript function, validate_vitals(), that when
##         called will return a list of fields that have attributes set to
##         required but do not have an attribute selected when a value has
##         been entered.
##
## Description: Creates a JavaScript function for validating required attribs
##############################################################################
sub add_validation_javascript {
  my $self = shift;
 
  my $numericOnly = $self->get_numeric_only() ? 'true' : 'false';

  my $json = new JSON;
  my $vitalSignData = $json->encode( $self->{'vital_sign_data'} );
  
  my $vsPrevious = $json->encode(  $self->{'previous'} || {} );

  my $vsFlowsheet = $json->encode( $self->{'flowsheet'} || {});

  my $return_js = qq(
    <script type="text/javascript">
      window.vitalSignsEnabled = true;
      window.validate_vitals = true;
      window.vitalsNumericOnly = $numericOnly;
      var vitalSignData = $vitalSignData;
      var vsPrevious = $vsPrevious;
      var vsFlowsheet = $vsFlowsheet;
  );
  
  $return_js .= $self->_get_date_info() . qq(
      function requireAttribute(callingFields,selId) {
        var selIdObj   = jQuery('#' + selId);
        var selIdObj_1 = jQuery('#' + selId + '_1');
        if (!selIdObj.length && !selIdObj_1.length) {
            return;
        }
        var nav = navigator.userAgent;
        // var isChrome = nav.indexOf("Chrome")>0;
        // var isFirefox = nav.indexOf("Firefox")>0;
        var isIE8 = nav.indexOf("MSIE")>0;
        //var isEI11 = nav.indexOf("Trident")>0 && nav.indexOf("rn:11")>0;
        if ( isIE8 ) {
          selIdObj   = jQuery('#' + selId + '_span');
          selIdObj_1 = jQuery('#' + selId + '_1_span');
        }
        
        var setRequired = false;
        if (typeof(callingFields) == 'object' && callingFields.length) {
          for(var i=0; i<callingFields.length; i++) {
            var fld = document.getElementById(callingFields[i]);
            if (/\\S/.test(fld.value)) {
              setRequired = true;
              break;
            }
          }
        } else {
          setRequired = (/\\S/.test(callingFields.value));
        }
    
        if (setRequired) {
          if ( selIdObj.length )   selIdObj.addClass('required_border');
          if ( selIdObj_1.length ) selIdObj_1.addClass('required_border');
        }
        else {
          if ( selIdObj.length )   selIdObj.removeClass('required_border');
          if ( selIdObj_1.length ) selIdObj_1.removeClass('required_border');
        }
      }
    </script>
  );

  return $return_js;
}

##############################################################################
##
## Subname: delete_vs_entry
##
## Input: $self - reference to the object
##
## Return: The code for a JavaScript function, validate_vitals(), that when
##         called will return a list of fields that have attributes set to
##         required but do not have an attribute selected when a value has
##         been entered.
##
## Description: Creates a JavaScript function for validating required attribs
##############################################################################
sub delete_vs_entry {
  my $MP   = shift;
  my $IBEX = shift;
  my $emr  = shift;
  my $DEL  = shift;
  my $USER = shift;
  

  my $IDB  = IBEX::DB->allocate();
  my $DRS  = $MP->drs();
  my $SITE = $DRS->get_field('site');
  my $org  = $MP->org()->get_all_fields();
  my $ROOT = $org->{'root'};
  my $pat  = $MP->pat($IBEX);
  my $patient = $pat->get_all_fields();
  my $table = $pat->get_table();

  # Collect all the FLOWSHEET and FLOWSHEET ATTRIBUTES line in the chart
  my (%flowsheet_attribute_entry, %flowsheet_entry);
  foreach my $line ( @{$emr->get_active_emr_lines( IBEX::EMR::NCT_FLOWSHEET() ) } ) {
    if ( $line->{'section'} eq IBEX::EMR::SECT_FLOWSHEET_ATTRIB() ) {
      $flowsheet_attribute_entry{$line->{'user_time'}} = IBEX::EMR::Line->new($line)->data();
    }
    if ( $line->{'section'} eq IBEX::EMR::SECT_FLOWSHEET() ) {
      $flowsheet_entry{$line->{'user_time'}} = $line;
    }
  }
  
  # Delete the selected unsigned flowsheet entry for the current user.
  # This routine also deletes all documentation associated with this entry,
  # by deleting all lines with a chart_xref sub that matches the flowsheet
  # entry's chart_xref value.  If the patient is on the tracking board,
  # process the active flowsheet entries using the 'vscompare' routine to
  # gather the values to be stored in the 'pat' table for the vital signs,
  # or clear the values if no active flowsheet entries exist.
  my ( @valid_deletes, @ia );
  my $vsuser = 0;
  my $matching_xref;
  foreach my $line ( @{$emr->get_emr_lines()} ) {
    if ( $line->{ 'nct' } == IBEX::EMR::NCT_DIG_SIG() && $line->{ 'user' } == $USER ) {
      @valid_deletes = @ia = (); # we can not delete entries already signed for
    } else {
      push @valid_deletes, $line;
      if ( $line->{ 'nct' } == IBEX::EMR::NCT_FLOWSHEET() && $line->{ 'status' } ne IBEX::EMR::INACTIVE() ) {
        if ( $line->{ 'doc_id' } eq $DEL && $line->{ 'user' } == $USER ) {
          if ( $line->{ 'chart_xref' } =~ /\S/ ) {
            $matching_xref = $line->{ 'chart_xref' };
          } else {
            push @ia, $line->{ 'line_number' };
          }
        }
      }
    }
  }

  # Get the line numbers to inactivate.  Inactivate all lines that match
  # the chart_xref of the flowsheet entry we are deleting.
  # Will need to look at both Flowsheet and Triage nct type lines.
  if ( $matching_xref =~ /\S/ ) {
    @ia = (
      map { $_->{ 'line_number' } }
        grep {
        (
          $_->{ 'chart_xref' } eq $matching_xref
            && (    $_->{ 'nct' } == IBEX::EMR::NCT_FLOWSHEET()
                 || $_->{ 'nct' } == IBEX::EMR::NCT_TRIAGE()
                 || $_->{ 'part' } eq 'VITAL SIGNS' )
        )
        } @valid_deletes
    );
  }

  my ( $bp, $pulse, $resp, $temp, $pain, $o2_sat, $bps, $bpd, $o21, $o22,
       $vitaltime_no_secs, %vs, %patvs, $most_recent_vs, $there_is_fsdata,
       $map, $end_tidal);
  foreach my $key ( sort { $b cmp $a } keys %flowsheet_entry ) {
    next if $flowsheet_entry{ $key }->{ 'doc_id' } eq $DEL;

    $vitaltime_no_secs = substr( $key, 0, 12 )
      if $vitaltime_no_secs < substr( $key, 0, 12 );

    my @vitals = @{IBEX::EMR::Line->new($flowsheet_entry{ $key })->data()};

    $bp     = $vitals[0] if $bp !~ /\S/;
    $pulse  = $vitals[1] if $pulse !~ /\S/;
    $resp   = $vitals[2] if $resp !~ /\S/;
    $temp   = $vitals[3] if $temp !~ /\S/;
    $pain   = $vitals[4] if $pain !~ /\S/;
    $o2_sat = $vitals[5];
    $vsuser = $flowsheet_entry{ $key }->{ 'user' };
    $map    = $vitals[7] if $map !~ /\S/;
    $end_tidal = $vitals[8] if $end_tidal !~ /\S/;

    ( $bps, $bpd ) = split /\//, $bp if $bps !~ /\S/ && $bpd !~ /\S/;

    unless ( $o21 =~ /\S/ || $o22 =~ /\S/ ) {
      if ( $o2_sat =~ /\son\s/ ) {
        ( $o21, $o22 ) = split /\son\s/, $o2_sat;
      }
      else {
        $o21 = $o2_sat;
        $o22 = $flowsheet_attribute_entry{ $key }->[5];
      }
    }

    my %vital_values = (
     'vspulse' => $pulse,
     'vsresp'  => $resp,
     'vstemp'  => $temp,
     'vspain'  => $pain,
     'vso21'   => $o21,
     'vsdia'   => $bpd,
     'vssys'   => $bps,
     'vso22'   => $o22,
     'vsuser'  => $vsuser,
     'vsmap'   => $map,
     'vsendtidal' => $end_tidal,
    );

    if ($pulse =~ /\S/ || $resp =~ /\S/ || $temp =~ /\S/ || $pain =~ /\S/ ||
        $bps   =~ /\S/ || $bpd  =~ /\S/ || defined $o21  || defined $o22
        || $map =~ /\S/ || $end_tidal =~ /\S/) {
      $there_is_fsdata = 1;

      # If already collected the most recent vitals get the next most recent
      if ($most_recent_vs) {
        %patvs = %vital_values;
      # Collect the most recent vitals from the chart
      } else {
        %vs = %vital_values;
        $most_recent_vs = 1;
      }
    }

    if ((defined $o21 || defined $o22) && !grep { !/\S/ } values %vital_values) {
      last;
    }
  }

  if ( @ia ) {    # there is an entry to delete (make inactive)
    require 'lib04.ibx';
    require 'lib34.ibx';

    my %vsflags =
      IBEX::VITALS::vscompare(
                               $patient->{ 'age' },
                               $patient->{ 'ageunits' },
                               \%vs,
                               \%patvs,
                               undef,
                               $ROOT,
                               $org->{ 'vscs' }
                             );

    $emr->inactive( @ia );
    IBEX::CHART::on_chart_write($IDB, $IBEX, $USER, $SITE, $org);
    if ( $table eq 'pat' ) {
      my $fssql = $there_is_fsdata ? undef : "ord16='',";
      $IDB->execute(
        "UPDATE pat SET vsdate='$vitaltime_no_secs',vsuser=$vsuser,
         vssys='$vs{'vssys'}',vsdia='$vs{'vsdia'}',vsmap='$vs{'vsmap'}',vspulse='$vs{'vspulse'}',
         vsresp='$vs{'vsresp'}',vstemp='$vs{'vstemp'}',vspain='$vs{'vspain'}',
         vsendtidal='$vs{'vsendtidal'}',
         vso2='$vs{'vsO2'}',ord11='$vsflags{'vsbp'}',
         ord12='$vsflags{'vspulse'}',ord13='$vsflags{'vsresp'}',
         ord14='$vsflags{'vstemp'}',ord15='$vsflags{'vspain'}',
         vsmaplevel='$vsflags{'vsmap'}',
         vsendtidallevel = '$vsflags{'vsendtidal'}',
         $fssql ord23='$vsflags{'vso21'}'
         WHERE ibex='$IBEX' AND site=$SITE"
      );

      # process vitals trigger file
      my %inactives = map { $_ => 1 } @ia;
      my ($sys_time, @flow_lines);
      foreach my $line ( @valid_deletes ) {
        next unless $inactives{ $line->{ 'line_number' } };
        # Only look at FLOWSHEET type nct lines
        if ( !$sys_time && $line->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET() ) {
          # First FLOWSHEET vitals type line
          $sys_time = $line->{ 'sys_time' };
          push @flow_lines, $line;
        } elsif ( $line->{ 'sys_time' } eq $sys_time ) {
          # Implied 2nd FLOWSHEET line for vitals attributes
          push @flow_lines, $line;
          my $vitals = IBEX::VITALS::vs_trigger_prep(\@flow_lines);
          IBEX::VITALS::vs_triggers($vitals, $patient, $org, $DRS->get_all_fields(), 1);
          $sys_time = '';
          @flow_lines = ();
        }
      }

    }
  }
}

##############################################################################
##
## Subname: generate_vs_data_range_hash
##
## Input: reference to a hash with keys of
##        (site, vital_sign_type_name)
##
##
##
## Return: undef or a data hash in the format of
##         { normalLow => x, normalHigh => x, panicLow => x, panicHigh => xx}
##         in which all the keys are optional, but at least there is one key.
##
## Description: generates data hash for a particular vital sign property
##############################################################################
sub generate_vs_data_range_hash {
  my $ref = shift;

  my $site = $ref->{'site'};
  my $type = $ref->{'type'};

  return undef if (!$site || !$type);

  my $sql = "SELECT ageEnd, value, vital_range_types.name 
            FROM vital_ranges
            LEFT JOIN vital_range_types ON vital_range_types.id = vital_ranges.rangeTypeId
            LEFT JOIN vital_types ON vital_types.id = vital_ranges.typeId
            WHERE site = ?
              AND vital_types.name = ?
            ORDER BY ageEnd, vital_range_types.position";

  my $db = IBEX::DB->allocate();

  my %data_range;
  while (my $row = $db->select_rows($sql, $site, $type)) {
      unless (exists ($data_range{$row->{'ageEnd'}})) {
        $data_range{$row->{'ageEnd'}} = {};
      }

      # Normalize the name from 'Panic low' to 'panicLow' for the js keys
      $row->{'name'} = lc($row->{'name'});
      $row->{'name'} =~ s/\s([a-z])/\U$1/g; # Capitalize the first letter after the each space
      $row->{'name'} =~ s/\s//g;

      $data_range{$row->{'ageEnd'}}->{$row->{'name'}} = $row->{'value'};
  }

	if ( %data_range ) {
    # use -1 as the key to have the smallest number and the biggest number as normalLow
    # and normalHigh, or panicLow and panicHigh if they are avaiable.
    my @age_group_array = sort {$a <=> $b} keys(%data_range);
    my $low = shift @age_group_array;
    my $high = pop @age_group_array;
 

    if ($data_range{$low}->{'panicLow'}) {
        $data_range{'-1'}->{'panicLow'} = $data_range{$low}->{'panicLow'};
    }

    if ($data_range{$high}->{'panicHigh'}) {
        $data_range{'-1'}->{'panicHigh'} = $data_range{$high}->{'panicHigh'};
    }


    if ($data_range{$low}->{'normalLow'}) {
        $data_range{'-1'}->{'normalLow'} = $data_range{$low}->{'normalLow'};
    }

    if ($data_range{$high}->{'normalHigh'}) {
        $data_range{'-1'}->{'normalHigh'} = $data_range{$high}->{'normalHigh'};
    }


    return \%data_range;
  } else {
    return undef;
  }
}

###############################################################################
##
##  Subname: get_type_order
##
##  Input: 
##
##  Return: array of vital sign types in order of position for current site
##
##  Description: Query the database vital_signs tables to retrieve the order
##                 of vital sign headers
##
###############################################################################
sub get_type_order {
  my $site = shift;
  my $db = shift;

  my $sql = "SELECT name FROM vital_signs
             WHERE site = ? AND enabled = 1
             ORDER BY position";

  my @order;
  
  unless (defined $db) {
    $db = IBEX::DB->allocate();
  }
  while(my $row = $db->select_rows($sql, $site)) {
    push @order, $row->{'name'};
  }

  return @order;

}


###############################################################################
##
##  Subname: get_att_html
##
##  Input: $self  - reference to the object.
##         $vital - the vital sign
##
##  Return: HTML to create the dropdown for the attributes for a vital sign
##
##  Description: Given a vital sign it returns the HTML to render the dropdown
##               for the attributes.
##
###############################################################################
sub get_att_html {
  my $self  = shift;
  my $vital = shift;

  return $self->{ $vital }->{ 'att_html' };
}

###############################################################################
##
##  Subname: get_html
##
##  Input: $self  - reference to the object.
##         $vital - the vital sign
##
##  Return: HTML to create the field to enter the data for a vital
##
##  Description: Given a vital sign it returns the HTML to render the field
##               to enter the vitals.
##
###############################################################################
sub get_html {
  my $self  = shift;
  my $vital = shift;

  return $self->{ $vital }->{ 'html' };
}

###############################################################################
##
##  Subname: get_label
##
##  Input: $self  - reference to the object.
##         $vital - the vital sign
##
##  Return: label for a vital sign
##
##  Description: Given a vital sign it returns the label to be displayed.
##
###############################################################################
sub get_label {
  my $self  = shift;
  my $vital = shift;

  my $label = $self->{ $vital }->{ 'label' };

  return $label;
}

###############################################################################
##
##  Subname: get_numeric_only
##
##  Input: $self  - reference to the object.
##
##  Return: numeric entry only flag
##
##  Description: Return 1 when only numeric entries are allowed.
##
###############################################################################
sub get_numeric_only {
  my $self  = shift;

  return $self->{ 'numeric_only' };
}

###############################################################################
##
##  Subname: get_show_req
##
##  Input: $self  - reference to the object.
##         $vital - the vital sign
##
##  Return: show_req for a vital sign
##
##  Description: Given a vital sign it returns the show_req to be displayed.
##
###############################################################################
sub get_show_req {
  my $self  = shift;
  my $vital = shift;

  return $self->{ $vital }->{ 'show_req' };
}

##############################################################################
##
##  Subname: render_vs_fields
##
##  NOTE: If working with a template the $show_bp contains a comma delimited
##        list of vitals that want to be displayed.
##
##  Input: $self - reference to the object.
##
##  Return: Initializes members of the object.
##
##  Description: This method renders all the code needed to display vital signs
##               on a page including the JavaScript to  check for required
##               values.  This is accomplished by calling internal methods
##               which initializes values in the object.
##
###############################################################################
sub render_vs_fields {
  my $self = shift;

  ## Sets the labels for each vital
  $self->{ BP() }->{ 'label' }     = BP_LABEL;
  $self->{ MAP() }->{ 'label' }    = MAP_LABEL;
  $self->{ PULSE() }->{ 'label' }  = PULSE_LABEL;
  $self->{ RESP() }->{ 'label' }   = RESP_LABEL;
  $self->{ TEMP() }->{ 'label' }   = TEMP_LABEL;
  $self->{ PAIN() }->{ 'label' }   = PAIN_LABEL;
  $self->{ O2_SAT() }->{ 'label' } = O2_SAT_LABEL;
  $self->{ ET_CO2() }->{ 'label' } = ET_CO2_LABEL;
  if ( $self->{ STRUCT_TIME() }->{ 'show_req' } ) {
    $self->{ STRUCT_TIME() }->{ 'label' } = STRUCT_TIME_LABEL;
  }

  ## Create the HTML code to display the vital attributes
  ## Contains the complete HTML code that can be used inside a <TD> tag
  my %attrib_name = (
    BP()     => 'BP',
    PULSE()  => 'Pulse',
    RESP()   => 'Resp',
    TEMP()   => 'Temp',
    PAIN()   => 'Pain',
    O2_SAT() => 'O21'
  );
  my $class = $self->{ 'template' } ? "TBuilder Widget TextField" : '';
  foreach my $vital (keys(%{ATTRIBUTE_TYPE()})) {
    if ( $self->{ $vital }->{ 'show_req' } ) {
      my $name = $self->{ 'template' }
        ? ( '^S^VVEA' . $attrib_name{ $vital } )
        : ( 'VVEA' . $attrib_name{ $vital } );
      push
        @{ $self->{ 'validation_javascript' } },
        {
          'vital'       => $vital,
          'field_name'  => $name,
        };
    }
  }
}

###############################################################################
##
##  Subname: vitals_order
##
##  Input: $self  - reference to the object.
##         $order - Controls the order in which the vitals will be displayed.
##
##          NOTE: standard is the default.
##          'standard' - 'bp', 'pulse', 'resp', 'temp', 'pain', 'o2_sat', 'struct_time'
##          'reverse'  - 'struct_time', 'o2_sat', 'pain', 'temp', 'resp', 'pulse', 'bp'
##          'custom'   - custom order using the strings above,
##           Examples:
##            $object->vitals_order()
##            $object->vitals_order('standard')
##            $object->vitals_order('reverse')
##            $object->vitals_order('custom', 'pulse', 'struct_time', 'bp', 'pain', 'o2_sat', 'resp', 'temp')
##
##  Return: Array with the proper values to display the vitals in the order specified.
##
##  Description: Allows the ability to specifiy a particular order for listing
##               the vital signs.
##
###############################################################################
sub vitals_order {
  my $self  = shift;
  my $order = lc( shift );

  my @order;
  unless ( $order eq 'custom' ) {
    @order = ( BP, PULSE, RESP, TEMP, PAIN, O2_SAT );
    push @order, STRUCT_TIME
      if $self->{ STRUCT_TIME() }->{ 'show_req' };
  }
  if ( $order eq 'reverse' ) {
    @order = reverse( @order );
  }
  elsif ( $order eq 'custom' ) {
    foreach ( @_ ) {
      if ( $_ eq STRUCT_TIME ) {
        push @order, $_ if $self->{ $_ }->{ 'show_req' };
      }
      else {
        push @order, $_;
      }
    }
  }

  return @order;
}


sub get_vs_range_for_age {
  my ($site, $age, $db) = @_;

  unless ($db) {
    $db = IBEX::DB->allocate();
  }

  if ($age < 0) {
    $age = 0;
  }

  # Age could be higher than the max range values, use the max value then
  my $sql = "SELECT max(ageEnd) as maxAge FROM vital_ranges WHERE site = ?";
  my $maxAge = $db->select_row($sql, $site)->{'maxAge'} - 1;

  if ($age > $maxAge) {
    $age = $maxAge;
  }

  $sql = "SELECT vital_ranges.value, vital_types.name as vitalType, vital_range_types.name AS vitalRange   
            FROM vital_ranges
            LEFT JOIN vital_types ON vital_types.id = vital_ranges.typeId
            LEFT JOIN vital_range_types ON vital_range_types.id = vital_ranges.rangeTypeId
            WHERE ageStart <= ? AND ? < ageEnd
              AND site = ?";

  my $vs_range = {};
  my $rows = 0;
  while (my $row = $db->select_rows($sql, $age, $age, $site)) {
    $vs_range->{$row->{'vitalType'}}->{$row->{'vitalRange'}} = $row->{'value'};
    $rows++;
  }

  if ($rows == 0) {
    return undef;
  }

  return $vs_range;

}

###############################################################################
##
##  Subname: _get_date_info
##
##  Input: $self - reference to the object.
##
##  Return: $return_str - javascript based string of date declared variables
##
##  Description: Defines date related globals for use in the vital_signs.js file.
##
###############################################################################
sub _get_date_info {
  my $self = shift;

  my ($Mdy, $dMy, $ydM, $yMd) = ('false', 'false', 'false', 'false');
  if ($self->{'dateformat'} eq 'ddMMMyyyy') {
    $dMy = 'true';
  } elsif ($self->{'dateformat'} eq 'yyyyddMMM') {
    $ydM = 'true';
  } elsif ($self->{'dateformat'} eq 'yyyyMMMdd') {
    $yMd = 'true';
  } else {
    $Mdy = 'true';
  }
  # Add date format global
  my $return_str = '      var dateformat = {"dmy" : ' . $dMy . ", ";
  $return_str .= '"ydm" : ' . $ydM . ", ";
  $return_str .= '"ymd" : ' . $yMd . ", ";
  $return_str .= '"mdy" : ' . $Mdy . "};\n";
  # Add date timestamp global
  my $timestamp = IBEX::Time::timestamp();
  my $maxtimestamp = IBEX::Time::add_minutes(30,$timestamp);
  $maxtimestamp = substr($maxtimestamp,0,12) . '59';
  $return_str .= '      var servertimestamp = "' . $timestamp . '";' . "\n";
  $return_str .= '      var maxservertimestamp = "' . $maxtimestamp . '";' . "\n";

  return $return_str;
}

###############################################################################
##
##  Subname: _setup_vitals_info
##
##  Input: $self - reference to the object.
##         $vital - the vital sign
##         $show  - used when working with templates comma delimited list of
##                  vitals to be displayed.
##
##  Return: Initializes members of the object.
##
##  Description: Pulls vitals attributes and their display settings.
##
###############################################################################
sub _setup_vitals_info {
  my $self  = shift;

  my $ORG = $self->{'db'}->select_row("SELECT data_items,opts,dateformat FROM org WHERE site=?", $self->{'site'});
  my $org_opts = IBEX::OrgOptions->new( $ORG->{'opts'} );
  if ( $org_opts->get_option( IBEX::OrgOptions::VITAL_SIGNS_NUMERIC() ) eq IBEX::OrgOptions::NUMERIC_ONLY() ) {
    $self->{'numeric_only'} = 1;
  }
  
  my @vital_sign_data;
  my $sql = "
    SELECT 
      vsa.*, 
      vs.site, vs.enabled, vs.id AS vs_id, vs.name AS vs_name, vs.position AS vs_position,
      di.value AS data_item,
      di.value AS vs_data_item
    FROM vital_signs vs
    LEFT JOIN org ON org.site = vs.site
    LEFT JOIN vital_sign_attributes vsa ON vsa.parentId = vs.id
    LEFT JOIN data_items di ON org.site = di.site AND vs.data_item = di.name
    WHERE vs.site = ? AND vs.enabled = 1 AND di.type = 8
    ORDER BY vs.position, vsa.type, vsa.position, vsa.name";
  while ( my $row = $self->{'db'}->select_rows($sql, $self->{'vscs'}) ) {
    unless ( exists $vital_sign_data[$row->{'vs_position'}] ) {
      $self->{ $row->{'vs_name'} }->{ 'show_req' } = $row->{'data_item'};
      $vital_sign_data[$row->{'vs_position'}] = {
        'name'       => $row->{'vs_name'},
        'dataItem'   => $row->{'data_item'},
        'vsDataItem' => $row->{'vs_data_item'},
        'attributes' => []
      };
      for ( 0 .. 1 ) {
        push $vital_sign_data[$row->{'vs_position'}]->{'attributes'}, {
          'options' => [],
        };
      }
    }
    next if ! $row->{'status'} || $row->{'status'} eq 'I' || $row->{'data_item'} eq 'A';
    push @{$vital_sign_data[$row->{'vs_position'}]->{'attributes'}->[$row->{'type'}-1]->{'options'}}, {
      'code'     => $row->{'code'},
      'name'     => $row->{'name'},
      'status'   => $row->{'status'},
    };
  }
  $self->{'vital_sign_data'} = \@vital_sign_data;

  $self->{ STRUCT_TIME() }->{ 'show_req' } = $self->{ 'template' } ? 'A' : 'P';

  my @formatting_values = ($ORG->{'dateformat'} =~ /\[([^\]]+)\]/g);
  my $dateformat = join '', grep {$_ ne 'HHmm'} @formatting_values;
  $self->{'dateformat'} = $dateformat;
 
}

1;
