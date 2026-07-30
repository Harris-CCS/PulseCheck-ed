#!/usr/bin/perl

use strict;
use warnings;

use Cwd;
use Test::More qw/no_plan/;
use Test::Exception;

use TestMethods;
use TBuilder_TestMethods;
use IBEX::RenderObject;
use TBuilder::Element::Group;
use TBuilder::Widget;
use TBuilder::Widget::CheckAll;
use TBuilder::Widget::Checkbox;
use TBuilder::Widget::DateTimeCalendar;
use TBuilder::Widget::DropDown;
use TBuilder::Widget::PepidCalculator;
use TBuilder::Widget::RadioGroup;
use TBuilder::Widget::RiskInfo;
use TBuilder::Widget::RiskTutorial;
use TBuilder::Widget::SelectBox;
use TBuilder::Widget::Spacer;
use TBuilder::Widget::SubTitle;
use TBuilder::Widget::SuperCheckbox;
use TBuilder::Widget::TextField;
use TBuilder::Widget::TextBox;
use TBuilder::Widget::Title;
use TBuilder::Utils::Config;

# if parts are passed in from command line
my $parts = \@ARGV;

my $site = get_test_site();

# create some helper variables
my $markups = {
    'empty' => {
        'type'   => 'Markup',
    },
    'data'  => {
        'type'   => 'Markup',
        'params' => ['label','wording','selected']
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

my $test_data = {
    'type'   => 'Part',
    'groups' => [
    {
        'type'    => 'Group',
        'widgets' => [
        {
            'type'    => 'SubTitle',
            'markups' => [$markups->{'empty'}],
        },
        {
            'type'    => 'Checkbox',
            'markups' => [$markups->{'empty'},$markups->{'layer'}],
        },
        ]
    },
    {
        'type'    => 'Group',
        'widgets' => [
        $cb
        ]
    }
    ],
    'run'    => [
    {
        'sub'    => 'set_unique_names',
        'match'  => undef,
    },
    {
        'sub'    => 'site',
        'params' => [$site],
        'match'  => $site,
    },
    {
        'sub'    => 'layout_cols',
        'params' => [2],
        'match'  => 2,
    },
    {
        'sub'    => 'order_by',
    },
    {
        'sub'    => 'toJson',
    },
    ]
};

# Start with testing 'TBuilder::Element::Part'
my $test_part = make_object('Part');
dies_ok { $test_part->load; } 'cannot load without id';

# create a part and run tests
$test_part = make_object($test_data);
my $prev = $test_part->find({'site'=>$site,'name'=>$test_part->name});
if (@{$prev}) {
    ok($test_part->_pk($prev->[0]->{'id'}), 'use part id:'.$prev->[0]->{'id'});
}
lives_ok { $test_part->begin; } 'begin transaction';
lives_ok { $test_part->store; } 'store successful';
lives_ok { $test_part->commit; } 'commit transaction';

my $config = TBuilder::Utils::Config->new($site);

# test render and publish
check_html($test_part->render, 'render returns valid html');
check_html($test_part->render(1), 'render for publish returns valid html');
ok(my $file = $test_part->publish, 'published part');
my $path = $config->get_config('pub_dir').$file.'.txt';
$path =~ s/\s/_/g;
ok(-e $path, 'part file exists: '.$path);
check_html( $path, 'part file is valid html');

# test a random set from the database
$site = 1;
$config = TBuilder::Utils::Config->new($site);
if (!@{$parts}) {
    ok( $parts = $test_part->find({'site'=>$site,'status'=>'A'}), 'find(site=>'.$site.',status=>A) returns data' );
}
my $count = @{$parts};
if ($count > 100) {
    $count = 100;
}
for (my $i=0; $i<$count; $i++) {
    my $row;
    if ($count < @{$parts}) {
        my $num = int(rand($#{$parts}));
        $row = $parts->[$num];
    }
    elsif (ref $parts->[$i] eq ref []) {
        $row = $parts->[$i];
    }
    else {
        my $key = 'name';
        if ($parts->[$i] =~ /^\d+$/) {
            $key = 'id';
        }
        ok( my $found = $test_part->find({'site'=>$site,'status'=>'A',$key=>$parts->[$i]}), 'find('.$key.'=>'.$parts->[$i].') returns data' );
        next if !@{$found};
        $row = shift @{$found};
        if (@{$found}) {
            push @{$parts}, @{$found};
            $count += @{$found};
        }
    }

    ok( my $part = TBuilder::Element::Part->new, 'create new part:'.$row->{'name'}.' id:'.$row->{'id'} );
    lives_ok { $part->load($row->{'id'}); } '$part->load('.$row->{'id'}.') successful';
    lives_ok { $part->load($row); } '$part->load($row) successful';
    lives_ok { $part->load; } '$part->load sucessful';


    if (my @bad_text = clean_labels($part)) {
        diag(join "\n", 'Part contains bad text: '.$part->name,@bad_text);
    }
    check_html( $part->render(), $part->name.': $part->render returns valid html' );

    ok( my $js_file = $part->export, $part->name.': $part->export returns data' );
    check_json( $config->get_config('exp_dir').$js_file, $part->name.': $part->export returns valid json' );
    ok( $part->toXls, $part->name.': $part->toXls returns data' );
}

sub clean_labels {
    my $object = shift;

    my @bad;
    if (exists $object->{'LABEL'}) {
        my $label = $object->label;
        # IE actually renders the characters but HTML::Lint complains
        while ($label =~ s/([\xA0-\xFF])//) {
            push @bad, '+ - Bad character: 0x'.uc(unpack('H2',$1));
        }
        while ($label =~ s/(\<.*?\>)//) {
            push @bad, '+ - HTML tag: '.$1;
        }
        while ($label =~ s/(&(?![\S]+;))/&amp;/) {
          push @bad, '+ - Unescaped &';
        }
        if (@bad) {
            unshift @bad, '- Label contains bad text: '.$object->label;
        }
        $object->label($label);
    }
    foreach my $children ('groups','widgets','markups','layer') {
        if (exists $object->{uc $children}) {
            if (my $children = $object->$children) {
                if (ref $children eq ref []) {
                    foreach my $child (@{$children}) {
                        push @bad, clean_labels($child);
                    }
                }
                else {
                    push @bad, clean_labels($children);
                }
            }
            last;
        }
    }
    return @bad;
}
