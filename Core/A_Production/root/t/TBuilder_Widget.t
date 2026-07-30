#!/usr/bin/perl

use strict;
use warnings;

use Test::More qw/no_plan/;

use TestMethods;
use TBuilder_TestMethods;
use TBuilder::Element::Part;
use TBuilder::Element::Group;

BEGIN { use_ok('TBuilder::Widget'); }

# Start with testing the base class 'TBuilder::Widget'
my $obj = test_object('TBuilder::Widget');

ok( $obj->find('part'), 'find() returns data' );
is( $obj->get_height(), 15, 'get_height() returns 15' );
is( $obj->_init(), undef, '_init() returns undef' );

# Create some helper variables

# Some default tests
my $tests = [
{
    'sub'   => 'get_height',
},
{
    'sub'   => 'render',
},
{
    'sub'   => 'type',
    'match' => 'package',
},
{
    'sub'   => 'get_width',
    'match' => 200,
},
{
    'sub'   => 'get_num',
    'match' => 1,
},
];

# Some default markups
my $markups = {
    'empty' => {
        'type'   => 'Markup',
    },
    'data'  => {
        'type'   => 'Markup',
        'params' => ['label','wording','selected']
    },
    'risk'  => {
        'type'   => 'Markup',
        'params' => ['label','wording','selected'],
        'run'    => [
        {
            'sub'    => 'risk_factor',
            'params' => ['100'],
        },
        {
            'sub'    => 'risk_alert',
            'params' => ['100'],
        }
        ]
    },
    'cbd'   => {
        'type'   => 'Markup',
        'params' => ['label','wording','selected'],
        'run'    => [
        {
            'sub'    => 'charge_code_set',
            'params' => ['X'],
        },
        {
            'sub'    => 'charge_code_number',
            'params' => ['234'],
        }
        ]
    }
};
my $cb = {
    'type'    => 'Checkbox',
    'markups' => [$markups->{'empty'},$markups->{'data'}]
};
$markups->{'layer'} = {
    'type'   => 'Markup',
    'params' => ['label','wording','selected'],
    'layer'  => [
    {
        'type'    => 'Group',
        'widgets' => [$cb,$cb,$cb]
    }
    ]
};

# Some default widgets
my $widgets = [
{
    'type'    => 'Title',
    'markups' => [$markups->{'empty'}],
},
{
    'type'    => 'SubTitle',
    'markups' => [$markups->{'empty'}],
},
{
    'type'    => 'Checkbox',
    'markups' => [$markups->{'empty'},$markups->{'layer'}],
},
{
    'type'    => 'Checkbox',
    'markups' => [$markups->{'empty'},$markups->{'risk'}],
},
{
    'type'    => 'Checkbox',
    'markups' => [$markups->{'empty'},$markups->{'cbd'}],
},
{
    'type'    => 'DateTimeCalendar',
    'markups' => [$markups->{'empty'}],
},
{
    'type'    => 'DateCalendar',
    'markups' => [$markups->{'layer'}],
},
{
    'type'    => 'Spacer',
},
{
    'type'    => 'DropDown',
    'markups' => [$markups->{'empty'},$markups->{'layer'},$markups->{'data'}],
},
{
    'type'    => 'DropDown',
    'params'  => [],
    'markups' => [$markups->{'empty'},$markups->{'risk'},$markups->{'data'}],
},
{
    'type'    => 'RadioGroup',
    'markups' => [$markups->{'data'},$markups->{'data'},$markups->{'layer'}],
},
{
    'type'    => 'RadioGroup',
    'markups' => [$markups->{'risk'},$markups->{'data'},$markups->{'data'}],
},
{
    'type'    => 'SelectBox',
    'markups' => [$markups->{'layer'},$markups->{'layer'},$markups->{'data'},$markups->{'data'}],
},
{
    'type'    => 'SelectBox',
    'markups' => [$markups->{'risk'},$markups->{'layer'},$markups->{'layer'},$markups->{'data'},$markups->{'data'}],
},
{
    'type'    => 'SuperCheckbox',
    'markups' => [$markups->{'empty'},$markups->{'data'},$markups->{'data'}],
},
{
    'type'    => 'SuperCheckbox',
    'markups' => [$markups->{'empty'},$markups->{'layer'},$markups->{'data'}],
},
{
    'type'    => 'SuperCheckbox',
    'markups' => [$markups->{'empty'},$markups->{'risk'},$markups->{'data'}],
},
{
    'type'    => 'TextBox',
    'markups' => [$markups->{'data'}],
},
{
    'type'    => 'TextBox',
    'markups' => [$markups->{'layer'}],
},
{
    'type'    => 'TextBox',
    'markups' => [$markups->{'risk'}],
},
{
    'type'    => 'TextField',
    'markups' => [$markups->{'data'}],
},
{
    'type'    => 'TextField',
    'markups' => [$markups->{'layer'}],
},
{
    'type'    => 'TextField',
    'markups' => [$markups->{'risk'}],
},
{
    'type'    => 'RiskInfo',
    'markups' => [$markups->{'risk'}],
},
{
    'type'    => 'RiskTutorial',
    'markups' => [$markups->{'risk'}],
},
];


# Start building a part
my $part = make_object('Part');
$part->risk_vendor(1);
my $group = make_object('Group', $part);

# Add all the widgets and run the default tests
foreach my $w (@{$widgets}) {
    push @{$w->{'run'}}, @{$tests};
    my $widget = make_object($w,$group);
}

# Add pepid widgets without the default tests
my $pepid_widgets = [
{
    'type'    => 'PepidCalculator',
    'markups' => [$markups->{'empty'}],
    'run'     => [
    {
        'sub'    => 'label',
        'params' => ['tid0']
    },
    ]
},
{
    'type'    => 'PepidCalculator',
    'markups' => [$markups->{'empty'}],
    'run'     => [
    {
        'sub'    => 'label',
        'params' => ['psic']
    },
    ]
},
{
    'type'    => 'PepidCalculator',
    'markups' => [$markups->{'empty'}],
    'run'     => [
    {
        'sub'    => 'label',
        'params' => ['pedd']
    },
    ]
},
];

# Render the html and check the syntax
my @settings = (
    {
        'sub' => 'site',
        'set' => [255,1],
    },
    {
        'sub' => 'risk_vendor',
        'set' => [0,2,1],
    },
    {
        'sub' => 'risk_lights',
        'set' => [0,1],
    },
    {
        'sub' => 'cbd',
        'set' => [1],
    },
);
foreach my $setting (@settings) {
    my $sub = $setting->{'sub'};
    foreach my $set (@{$setting->{'set'}}) {
        foreach my $w (@{$pepid_widgets}) {
            my $widget = make_object($w,$group);
        }
        $part->$sub($set);

        my $comment = " with $sub($set)";

        chdir '..';
        check_html( $part->render, 'check final html'.$comment );
        chdir 't';
    }
}
