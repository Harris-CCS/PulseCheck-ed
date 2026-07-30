###
#	This script tests each widget type's caret markup.
#	It runs 10 test per widget on each side of the
#	name/value pair, a total of 20 test per widget type.
#	Not all possible combinations are tested and some
#	of the tested combinations may not be relevant.
###

use strict;
use Test::More qw/no_plan/;
use TestMethods;
use TBuilder::Widget::TextBox;
use TBuilder::Widget::TextField;
use TBuilder::Widget::DropDown;
use TBuilder::Widget::Checkbox;
use TBuilder::Widget::SuperCheckbox;
use TBuilder::Widget::RadioGroup;
use TBuilder::Widget::DateTimeCalendar;
use TBuilder::Element::Part;
use TBuilder::Element::Group;
use TBuilder::Meta::Tag;
use TBuilder::Meta::Markup;

my @vsort = qw(charge_code_prefix charge_code_set charge_code_number
  mdm wording is_abnormal score risk_factor identifier);

my %v = (
	'charge_code_prefix'   => [ 'Q',           '' ],
	'charge_code_set'      => [ 'S',           '' ],
	'charge_code_number'   => [ '999',         'QS999' ],
	'mdm'                  => [ '101',         '101' ],
	'wording'              => [ 'the wording', 'the wording' ],
	'is_abnormal'          => [ 1,             'U' ],
  'score'                => [ 'D',           'D' ],
	'risk_factor'          => [ '88',          '88' ],
	'identifier'           => [ '5555',        '5555' ],
);

my @wsort =
  qw(TBuilder::Widget::TextBox TBuilder::Widget::TextField TBuilder::Widget::DropDown
  TBuilder::Widget::Checkbox TBuilder::Widget::SuperCheckbox TBuilder::Widget::RadioGroup
  TBuilder::Widget::DateTimeCalendar);

my $w = {
	'TBuilder::Widget::TextBox' => {
		'name'  => '^$type$wording^$name^$qx^$risk^$identifier^$mdm',
		'value' => '',
		'type'  => 'c'
	},
	'TBuilder::Widget::TextField' => {
		'name'  => '^$type$wording^$name^$qx^$risk^$identifier^$mdm',
		'value' => '',
		'type'  => 'c'
	},
	'TBuilder::Widget::DropDown' => {
		'name'  => '^$type^$name^^$risk',
		'value' => '$wording^$qx^$abnormal^$identifier^^^$mdm',
		'type'  => 'd'
	},
	'TBuilder::Widget::Checkbox' => {
		'name'  => '^$type^$name^^$risk',
		'value' => '$wording^$qx^$abnormal^$identifier^^^$mdm',
		'type'  => 'd'
	},
	'TBuilder::Widget::SuperCheckbox' => {
		'name'  => '^$type^$name^^$risk',
		'value' => '$wording^$qx^$abnormal^$identifier^^^$mdm',
		'type'  => 'd'
	},
	'TBuilder::Widget::RadioGroup' => {
		'name'  => '^$type^$name^^$risk',
		'value' => '$wording^$qx^$abnormal^$identifier^^^$mdm',
		'type'  => 'd'
	},
	'TBuilder::Widget::DateTimeCalendar' => {
		'name'  => '^$type$wording^$name^$qx^$risk^$identifier^$mdm',
		'value' => '',
		'type'  => 'c'
	}
};

my $part = TBuilder::Element::Part->new();
$part->risk_lights(1);

foreach my $wclass (@wsort) {
	my $name = 'widget';
	my $ww   = $wclass->new( $name, $name );
  $ww->_parent($part);
	my $mm   = TBuilder::Meta::Markup->new;
	$ww->markups($mm);

	foreach my $vv (@vsort) {
		my %data = (
			'name'     => $name,
			'qx'       => '',
			'mdm'      => '',
			'risk'     => '',
			'abnormal' => ''
		);
		my $fvalue = $v{$vv}->[0];
		my $ovalue = $v{$vv}->[1];

		$mm->$vv($fvalue);

		my $nstring = $w->{$wclass}->{'name'};
		my $vstring = $w->{$wclass}->{'value'};

		$data{'type'}       = $w->{$wclass}->{'type'};
		$data{'wording'}    = $mm->wording;
		$data{'identifier'} = $mm->identifier;

		if ( $mm->risk_factor ) {
			$data{'risk'} = $v{'risk_factor'}->[1];
		}

		if ( $mm->score() eq 'D' ) {
			$data{'type'} = uc( $data{'type'} );
		}

		if ($mm->is_abnormal()) {
      if ( $wclass eq 'TBuilder::Widget::TextField'
				|| $wclass eq 'TBuilder::Widget::TextBox'
				|| $wclass eq 'TBuilder::Widget::DateTimeCalendar' ) {
        $data{'type'} = 'U';
      }
      else {
			  $data{'abnormal'} = 'U';
      }
		}

		if ( $mm->charge_code_prefix && $mm->charge_code_set && $mm->charge_code_number ) {
			$data{'qx'} = $v{'charge_code_number'}->[1];
		}

		if ( $mm->mdm ) {
			$data{'mdm'} = $v{'mdm'}->[1];
		}

		$nstring = substitute( $nstring, \%data );
		$vstring = substitute( $vstring, \%data );

		is( $mm->get_name_attr(), $nstring, $wclass . '//' . $vv . '//name' );
    if ($vstring) {
      is( $mm->get_value_attr(), $vstring, $wclass . '//' . $vv . '//value' );
    }
    else {
      ok( !$mm->get_value_attr(), $wclass . '//' . $vv . '//value' );
    }
	}

	if ( $wclass eq 'TBuilder::Widget::Checkbox' ) {
		my $mm1 = TBuilder::Meta::Markup->new;
		$ww->markups($mm1);
		ok( $mm1->get_label eq $name, $wclass . '//label' );
	}
	elsif ( $wclass eq 'TBuilder::Widget::SuperCheckbox' ) {
		my $mm1 = TBuilder::Meta::Markup->new;
		my $mm2 = TBuilder::Meta::Markup->new;
		$ww->markups( $mm1, $mm2 );
		ok( $mm2->get_label eq 'No ' . $name, $wclass . '//label' );
	}
	else {
		ok( $mm->get_label eq $name, $wclass . '//label' );
    check_json($ww->toJson, $wclass.'//json');
	}

	my $grp = TBuilder::Element::Group->new('grp');
	$grp->widgets(
		TBuilder::Widget::TextField->new( $name, $name ),
		TBuilder::Widget::Checkbox->new( $name,  $name )
	);
	
	$mm->layer($grp);    
	ok($mm->layer == $grp, 'TBuilder::Element::Markup//layer');
}

sub substitute {
	my ( $string, $r ) = @_;

	while ( my ( $k, $v ) = each %$r ) {
		$string =~ s/\$$k/$v/g;
	}
	$string =~ s/\^*$//g;
	return $string;
}
