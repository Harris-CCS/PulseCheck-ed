###################################################
# Class that transforms the SOM object previously
# fetched by WS.pm for
# (1) get_med_calc_by_id: TBuilder::Element::Group
# (2) get_med_calc_result: textual result
# (3) get_all_med_calc: HTML dropdown.
# The results can be retrieved by result() for 2,3
# and group() for 1.
###################################################

package TBuilder::Utils::Pepid::Transformer;
use strict;
use TBuilder::Widget::SubTitle;
use TBuilder::Widget::SuperCheckbox;
use TBuilder::Widget::TextField;
use TBuilder::Widget::DropDown;
use TBuilder::Widget::PepidResult;
use TBuilder::Widget::DateTimeCalendar;
use TBuilder::Utils::Pepid::DataMatcher;

sub new {
    my $class = shift;
    my $som = shift;
    my $self  = {
        'SOM'    => undef,
        'RESULT' => undef,
    };
    bless( $self, $class );

    $self->som($som) if $som;
    return $self;
}

sub som {
    my $self = shift;
    my $som = shift;
    if ($som) {
        $self->{'SOM'} = $som;
        $self->_transform;
    }
    return $self->{'SOM'};
}

sub result {
    my $self = shift;
    return $self->{'RESULT'};
}

sub _transform {
  my $self = shift;
  my $som  = $self->{ SOM };

  if ( $som->match( '//GetMedCalcByIDResponse' ) ) {
    $self->_get_med_calc_by_id;
  }
  elsif ( $som->match( '//getAllMedCalcResult' ) ) {
    $self->_get_all_med_calc;
  }
  elsif ( $som->match( '//GetMedCalcResultResponse' ) ) {
    $self->_get_med_calc_result;
  }
  else {
    die "No HTML output for this web service defined!";
  }
}

sub _get_med_calc_result {
    my $self = shift;
    my $som  = $self->{ SOM };
    my @html;

    my $i = 0;
    foreach my $result ( $som->valueof( "//Results/Result" ) ) {
        $i++;
        my @ans;
        foreach my $answer ( $som->valueof( "//Results/[$i]/Answers/Answer" ) ) {
            my $ans;
            if ( $result->{'ResultType'} eq 'Float' ) {
                $ans = sprintf( "%.3f", $answer->{'Outcome'} );
            }
            else {
                $ans = $answer->{'Outcome'};
            }
            my $unit = $answer->{'Unit'} || $result->{'StaticUnit'};
            if ( $unit ne 'Datetime' ) {
                $ans .= ' '.$unit;
            }
            push @ans, $ans;
        }
        my $html = $result->{'Name'}.' '.(shift @ans);
        $html .= ' ('.(join ', ', @ans).')' if (@ans);
        push @html, $html;
    }
    $self->{'RESULT'} = join ', ', @html;
    return;
}

sub _get_all_med_calc {
  my $self = shift;
  my $som  = $self->{ SOM };
  my $html = "<select name=\"MedCalcID\">\n";

  foreach my $v ( $som->valueof( '//MedCalcIndex' ) ) {
    $html .= "\t<option value=\"" . $v->{ MedCalcID } . '">';
    $html .= $v->{ Title };
    $html .= "</option>\n";
  }
  $html .= "</select>\n";
  $self->{'RESULT'} = $html;
}

sub _get_med_calc_by_id {
    my $self    = shift;
    my $som     = $self->{ SOM };
    my $title   = $som->valueof( '//Title' );
    my $calc_id = 'pepid::'.$som->valueof( '//MedCalcID' );
    my $comment = $som->valueof( '//Shortcomment' );
    my $class   = 'pepid_field';

    my $wid = TBuilder::Widget::SubTitle->new( $calc_id.'::title', $title );
    $wid->markups( TBuilder::Meta::Markup->new( $title.':' ) );
    push @{$self->{'RESULT'}}, $wid;

    my $i = 0;
    foreach my $v ( $som->valueof( '//Inputs/Input' ) ) {
        my $widget;
        $i++;

        if ( $v->{ InputType } eq 'Enum' ) {
            my @opts;
            foreach my $o ( $som->valueof( "//Inputs/[$i]/Options/Option" ) ) {
                push @opts, [ $o->{ Text }, $o->{ Value }, $o->{ Selected } ];
            }

            if ( @opts == 2 && ( $opts[0][0] eq 'No' && $opts[1][0] eq 'Yes' )
                || ( $opts[0][0] eq 'Yes' && $opts[1][0] eq 'No' ) ) {
                # SuperCheckbox
                $widget = TBuilder::Widget::SuperCheckbox->new( $calc_id . '::' . $v->{ Var }, $v->{ Name } );
                $widget->tag->class( $class );
                $widget->markups( TBuilder::Meta::Markup->new );

                my @mkup;
                foreach my $o ( @opts ) {
                    push @mkup, TBuilder::Meta::Markup->new( $o->[0], $v->{ Name }.': '.$o->[0].'<'.$o->[1].'>' );
                }

                if ( $mkup[0]->label eq 'Yes' ) {
                    $widget->markups( @mkup );
                }
                else {
                    $widget->markups( reverse @mkup );
                }
            }
            else {
                # Dropdown
                $widget = TBuilder::Widget::DropDown->new( $calc_id . '::' . $v->{ Var }, $v->{ Name } );
                $widget->tag->class( $class );
                $widget->markups( TBuilder::Meta::Markup->new );
                foreach my $o ( @opts ) {
                    $widget->markups(TBuilder::Meta::Markup->new($o->[0], $v->{ Name }.': '.$o->[0].'<'.$o->[1].'>'));
                }
            }
        }
        elsif ( $v->{ InputType } eq 'Datetime' ) {
            #Date
            $widget = TBuilder::Widget::DateCalendar->new( $calc_id . '::' . $v->{ Var }, $v->{ Name } );
            $widget->tag->class( $class );
            $widget->markups( TBuilder::Meta::Markup->new( $v->{'Name'}, $v->{ Name } . ': ' ) );
        }
        else {
            # Int, float (Text field)
            $widget = TBuilder::Widget::TextField->new( $calc_id . '::' . $v->{ Var }, $v->{ Name } );
            $widget->tag->class( $class );
            $widget->markups( TBuilder::Meta::Markup->new( $v->{ Name }, $v->{ Name }.':' ) );
        }

        push @{$self->{'RESULT'}}, $widget;

        my $m = TBuilder::Utils::Pepid::DataMatcher->new;
        $m->check( $widget );
        $widget->add_javascript( $m->result( 'Match' ) );

        # Additional dropdown for unit selection
        if ( $v->{ DynamicUnit } ) {
            my $unit = TBuilder::Widget::DropDown->new( $calc_id . '::' . $v->{ Var } . '.u', 'Unit' );
            $unit->tag->class( $class );
            $unit->markups( TBuilder::Meta::Markup->new );
            foreach my $o ( $som->valueof( "//Inputs/[$i]/DynamicUnit/Option" ) ) {
                $unit->markups( TBuilder::Meta::Markup->new( $o->{ Text }, $o->{ Value } ) );
            }
            push @{$self->{'RESULT'}}, $unit;
        }
    }
    my $result = TBuilder::Widget::PepidResult->new( $calc_id . '::result', 'Result' );
    $result->markups( TBuilder::Meta::Markup->new );
    push @{$self->{'RESULT'}}, $result;
    return;
}

1;
