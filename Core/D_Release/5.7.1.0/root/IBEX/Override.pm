use strict;

## Package: IBEX::Override
##
## Purpose: Create an object to provide a json of an override popup
##
## Methods: new
##          get_override_display
##          set_override_options
##
## Tests:
##
## Note: override.js has the javascript functions done in the onMouseUp, onClick, etc.
package IBEX::Override;

use IBEX::Escape;
use IBEX::DB;
use IBEX::RenderObject;

## Method: new
##
## Purpose: Create a new IBEX::Override object
##
## Parameters: a hash of values to set in the object
##             db (required)  - an IBEX::DB object
##             cs             - the code share site used for the overrides
##             type           - the idx type of the override
##
## Returns: an IBEX::Override object
##
## Note: cs and type can be set later, but db is required
sub new {
  my $class = shift;

  my %inputs = @_;
  my $self = {};

  foreach (qw(cs db type)) {
    $self->{$_} = $inputs{$_};
  }

  $self->{'db'} = IBEX::DB->allocate($self->{'db'});

  bless $self, $class;

  $self->set_override_options($self->{'cs'}, $self->{'type'}) if $self->{'cs'} and $self->{'type'};

  return $self;
}

## Method: get_override
##
## Purpose: Get the json of the override popup (and its iframe)
##
## Parameters: 0 (optional) - the name of the override
##
## Returns: An array ref of the IBEX::RenderObjects of the override popup and the override iframe
sub get_override {
  my $self = shift;
  my $name = shift;

  return unless @{$self->{'overrides'}};

  my $obj = IBEX::RenderObject->new();
  my $main_div = $obj->append('fixed_header', 'div', {id      => 'override_layer',
                                                      style   => 'z-index:100;position:absolute;top:200px;left:200px;display:none;border:1px solid black;background-color:white;'});

  $main_div->append_child('div', {id          => 'override_titlebar',
                                  onMouseDown => 'startDrag(event)',
                                  style       => 'padding-left:5px;font-weight:bold;cursor:move;',
                                  class       => 'section',
                                  innerHTML   => 'Indicate Reason for ' . ($name ? $name . ' ' : '' ) . 'Override'})
           ->insert_after(
            'table', {width => '100%', align => 'center'},{'children' => [
              ['tbody', {'children' => [ ##when creating a table from js, <tbody> needs to be specified
                ['tr', {'children' => [
                  ['td', {'style' => 'padding-left:5px;padding-right:5px;'}, {'children' => [
                    ##IE doesn't do javascript rendering of radio buttons correctly, so innerHTML is getting set
                    (map { ['div', {style => 'padding-left:20px;text-indent:-20px;',
                                    innerHTML => "<input type='radio' value='$_->{'value'}' name='ovr_reason' onClick='flipOverrideReason(this)'>$_->{'description'}",
                                   }
                           ] } @{$self->{'overrides'}}),
                    ['textarea', {onBlur    => '_refocus();lengthCheck(this,255);',##make sure the length isn't too long
                                  onKeyDown => 'lengthCheck(this,255)',##make sure the length isn't too long
                                  id        => 'override_reason',
                                  name      => 'override_reason',
                                  style     => 'width:100%;margin-top:10px',
                                  rows      => 3,
                                  cols      => 15,
                                  disabled  => 'true',
                                  class     => 'disabled'}
                    ]]},
                  ]]},
                ],
                ['tr', {'children' => [
                  ['td', {align => 'right', style => 'white-space:nowrap;padding-right:5px;padding-bottom:5px'},
                         {children => [
                    ['button' => {type        => 'button',
                                  name        => 'ovr',
                                  id          => 'override_button',
                                  class       => 'btn size_med Blank_mid_normal',
                                  onClick     => 'hideOverride(false)',
                                  onMouseDown => 'btnMouseDown(this);',
                                  title       => 'Override'},
                                  {children   =>  [
                      ['span' => {class => 'btn_text',
                                  id => 'override_button_span',
                                  innerHTML => 'Override'}
                      ]]}
                    ],
                    ['span' => {class => 'spacer'}],
                    ['button' => {type        => 'button',
                                  name        => 'cancel',
                                  id          => 'cancel_button',
                                  class       => 'btn size_med Blank_mid_normal',
                                  onClick     => 'hideOverride(true)',
                                  onMouseDown => 'btnMouseDown(this);',
                                  title       => 'Cancel'},
                                  {children   =>  [
                      ['span' => {class     => 'btn_text',
                                  id        => 'override_button_span',
                                  innerHTML => 'Cancel'}
                      ]]},
                    ]]},
                  ]]},
                ]]}
              ]]}
            );

  my $iframe = $obj->append('fixed_header',
                            'iframe', {src         => '/blank.html',
                                       id          => 'override_iframe',
                                       style       => 'display:none;position:absolute;z-index:10;',
                                       frameborder => 0,
                                      }
                           );

  $self->{'override_object'} = $obj;
  return [$main_div, $iframe];
}

## Method: get_override_display
##
## Purpose: Get the json of the override popup (and its iframe)
##
## Parameters: 0 (optional) - the name of the override
##
## Returns: A json string of the override popup and its iframe, if overrides are set;
##          otherwise undef.
sub get_override_display {
  my $self = shift;

  unless ($self->{'override_object'}) {
    my $name = shift;
    return unless $self->get_override($name);
  }

  return $self->{'override_object'}->get_json;
}

## Method: set_override_options
##
## Purpose: Look the override codesets up in the database and set them in the object
##
## Parameters: 0 (required) - the code share site which has the override codeset
##             1 (required) - idx type of the overrides
##
## Returns: None
sub set_override_options {
  my $self = shift;
  my ($site, $idx_type) = @_;

  return unless $site and $idx_type;

  ##overrides are stored in misc2, not in name
  my @overrides;
  my $sql = q[select misc2 from idx where site = ? and type = ? and status='A' order by misc2];
  while (my $res = $self->{'db'}->select_rows($sql, $site, $idx_type)) {
    my $text = IBEX::Escape::html_escape($res->{'misc2'});
    push @overrides, {'value' => $text, 'description' => $text};
  }
  ##always have the option of 'Other'
  push @overrides, {'value' => '<OT>', 'description' => 'Other (Description required below)'};
  $self->{'overrides'} = \@overrides;
  undef $self->{'override_object'};##if we set new override options, the override object is not valid
  return;
}

1;
