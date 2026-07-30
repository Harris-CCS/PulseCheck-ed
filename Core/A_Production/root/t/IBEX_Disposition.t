use strict;
use warnings;

use Test::More qw/no_plan/;
use TestMethods;

use_ok('IBEX::DB');
use_ok('Data::Dumper');
use_ok('HTML::Lint');
use_ok('JSON');

my $idb = IBEX::DB->create();
my $obj = test_object('IBEX::Disposition', {}, {});

my @pat = (
    {},
    {
        'exittype' => 'INPT',
        'exitcode' => 'ADMT'
    },
    {
        'exittype' => 'INPT',
    },
    {
        'exitcode' => 'ADMT'
    },
    {
        'exittype' => 'bogus value',
        'exitcode' => 'bogus value',
    }
);
my @org = (
    {'exitcs'=>1},
    {'exitcs'=>24},
    {'exitcs'=>25}
);
my @dataitems = ('', 'A', 'P', 'R');
my @drs = (
    {'grid'=>'XXXXXXXXR'},
    {'grid'=>'XXXXXXXXW'},
    {'grid'=>'XXXXXXXXX'},
);

my $lint = HTML::Lint->new;
my ($dispo, $pat);
foreach $pat (@pat) {
    foreach my $org (@org) {
        foreach my $di (@dataitems) {
            foreach my $drs (@drs) {
                my @diag = split /\n/, Dumper({'pat'=>$pat,'org'=>$org,'data_items'=>$di,'drs'=>$drs});
                shift @diag;
                pop @diag;
                ok( $dispo = IBEX::Disposition->new($org,$drs,{'pat'=>$pat,'display'=>$di}), 'can create object IBEX::Disposition' ) or
                    diag( join "\n", @diag );
                isa_ok( $dispo, 'IBEX::Disposition', 'object $dispo' ) or
                    diag( join "\n", @diag );
                ok( my $html = $dispo->get_html, 'returned html' ) or
                    diag( join "\n", @diag );
                $lint->parse( $html );
                if (!ok( !$lint->errors, 'valid html' )) {
                    diag($_->as_string) foreach ($lint->errors);
                    diag( join "\n", @diag );
                }
                ok( $dispo->get_json($pat->{'exittype'},'ADMT'), 'returned json' ) or
                    diag( join "\n", @diag );
            }
        }
    }
}

no warnings;

my $JSON = new JSON();
my $obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->change_medrecon(1, 1);
my $new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_medrecon(1, 1) changed JSON output");
ok((grep { $_->{'action'} eq 'update' && $_->{'id'} eq 'dispotype'} @{$new_obj->{'actions'}}), "Found update to dispotype in JSON");
ok((grep { $_->{'action'} eq 'update' && $_->{'id'} eq 'medrecon'} @{$new_obj->{'actions'}}), "Found update to medrecon in JSON");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->change_medrecon(1, 0);
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_medrecon(1, 0) changed JSON output");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->change_medrecon(0, 0);
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_medrecon(0, 0) changed JSON output");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->{'change_medrecon'} = 0;
$dispo->get_medrecon();
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
is_deeply($obj, $new_obj, "JSON output unchanged when change_medrecon is set to 0");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->{'change_medrecon'} = 1;
$dispo->{'medrecon_dt_required'} = 0;
$dispo->get_medrecon();
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "get_medrecon() changed JSON output w/o medrecon_dt_required");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->change_medrecon(1, 1);
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_medrecon(1,1) changed JSON output");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->change_dropdown(1);
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_dropdown(1) changed JSON output");
ok((grep { $_->{'action'} eq 'delete' && $_->{'id'} eq 'exitcode' } @{$new_obj->{'actions'}}), "Found delete for exitcode after change_dropdown(1)");
ok((grep { $_->{'action'} eq 'insert' && $_->{'id'} eq 'title_exitcode' } @{$new_obj->{'actions'}}), "Found insert for new exitcode after change_dropdown(1)");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->remove_dropdown(IBEX::Disposition::EXITCODE());
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_dropdown(1) changed JSON output");
cmp_ok((grep { $_->{'action'} eq 'delete' && $_->{'id'} eq 'exitcode' } @{$new_obj->{'actions'}}), '>', (grep { $_->{'action'} eq 'delete' && $_->{'id'} eq 'exitcode' } @{$obj->{'actions'}}), "Found new delete for exitcode after remove_dropdown()");

$obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
$dispo->remove_dropdown(IBEX::Disposition::EXITTYPE());
$new_obj = $JSON->decode($dispo->get_json($pat->{'exittype'}, 'ADMT'));
cmp_ok(@{$obj->{'actions'}}, '<', @{$new_obj->{'actions'}}, "change_dropdown(1) changed JSON output");
ok((grep { $_->{'action'} eq 'delete' && $_->{'id'} eq 'exittype' } @{$new_obj->{'actions'}}), "Found delete for exittype after remove_dropdown()");
