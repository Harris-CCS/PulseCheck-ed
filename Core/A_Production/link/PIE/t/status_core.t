# verify access to the program and all modules for status_core.pm

use strict;
use POESIM;
use Test::More 'no_plan';
use Test::Exception;
use IBEX::DB;
use IBEX::Org;

my $dbh = IBEX::DB->allocate();

my ( $site, $instance, $type, $path ) = ( 1, 1, 'inbound', 'status' );
my $kernel = POESIM->new( $type, $path );
my $paths = $kernel->{'paths'};

use_ok('status_core');
my $mod = status_core->new($paths);
isa_ok( $mod, 'status_core' );
can_ok( $mod, 'new' );
can_ok( $mod, 'process_message' );
can_ok( $mod, 'insert_new_order' );
can_ok( $mod, 'insert_med_order' );
can_ok( $mod, 'update_med_order' );
can_ok( $mod, '_mail_status' );

# Find a FDB site that has forumulary values defined
my $site = find_fdb_site();
ok( defined $site, "Found test FDB" );

# ---------- Test get_org ----------
my $org;
dies_ok { $org = $mod->get_org() } 'get_org - no site';
lives_ok { $org = $mod->get_org($site) } 'get_org - site retrieved';
isa_ok( $org, 'IBEX::Org' );
lives_ok { $org = $mod->get_org($site) } 'get_org - site retrieved (cached)';
isa_ok( $org, 'IBEX::Org' );

# ---------- Test get_drugdb ----------
my $db;
dies_ok { $org = $mod->get_drugdb() } 'get_drugdb - no site';
dies_ok { $org = $mod->get_drugdb(999) } 'get_drugdb - invalid site';
lives_ok { $org = $mod->get_drugdb($site) } 'get_org - site retrieved';
isa_ok( $org, 'IBEX::DrugDB' );
lives_ok { $org = $mod->get_drugdb($site) } 'get_org - site retrieved (cached)';
isa_ok( $org, 'IBEX::DrugDB' );

# ---------- Test get_formulary ----------
my $formulary;
dies_ok { $formulary = $mod->get_formulary() } 'get_formulary - no site';
lives_ok { $formulary = $mod->get_formulary($site) }
'get_formulary - site retrieved';
isa_ok( $formulary, 'IBEX::Formulary' );
lives_ok { $formulary = $mod->get_formulary($site) }
'get_formulary - site retrieved (cached)';
isa_ok( $formulary, 'IBEX::Formulary' );

$mod->{options} = load_options($site);
$mod->{siteconf}->{frmcs} = $site;

# ---------- Test lookup_ndc using NDC value formulary code ----------
my $result;
$mod->{options}->{mednumber}->{val} = 'FRM';
my $ndc = load_medication_order_frm( $mod, $site );
lives_ok {
    $result = $mod->lookup_ndc(
        $site,
        $mod->{'obr_code'},
        $mod->{'obr_test'}
    );
}
'lookup_ndc (FRM)';
is( $result, $ndc, "Checking NDC: $ndc" );

# ---------- Test lookup_ndc using NDC value FDB code ----------
$mod->{options} = load_options($site);
$mod->{siteconf}->{frmcs} = $site;
$ndc = load_medication_order_fdb( $mod, $site );
$mod->{options}->{mednumber}->{val} = 'FDB';
lives_ok {
    $result = $mod->lookup_ndc(
        $site,
        $mod->{'obr_code'},
        $mod->{'obr_test'}
    );
}
'lookup_ndc (FDB)';
is( $result, $ndc, "Checking NDC: $ndc" );

# ---------- Test lookup_ndc using NDC value NDC code ----------
$mod->{options} = load_options($site);
$mod->{siteconf}->{frmcs} = $site;
$ndc = load_medication_order_ndc( $mod, $site );
$mod->{options}->{mednumber}->{val} = 'NDC';
lives_ok {
    $result = $mod->lookup_ndc(
        $site,
        $mod->{'obr_code'},
        $mod->{'obr_test'}
    );
}
'lookup_ndc (NDC)';
is( $result, $ndc, "Checking NDC: $ndc" );

my $drug_info = $mod->get_drug_info_by_ndc( $ndc, $site ); 
lives_ok { $drug_info = $mod->get_drug_info_by_ndc( $ndc, $site );  } 'call get_drug_info_by_ndc';

sub load_medication_order_fdb {
    my ( $status_core, $site ) = @_;
    my $query =
"SELECT TOP 1 * FROM frm where multum <> '' and site = ? ORDER BY NEWID()";
    my $result = $dbh->select_row( $query, $site );

    $status_core->{'obr_test'} = $result->{brand};
    $status_core->{'obr_code'} = $result->{multum};

    return $result->{ndc};
}

sub load_medication_order_frm {
    my ( $status_core, $site ) = @_;
    my $query =
"SELECT TOP 1 * FROM frm where aliencode <> '' and site = ? ORDER BY NEWID()";
    my $result = $dbh->select_row( $query, $site );

    $status_core->{'obr_test'} = $result->{brand};
    $status_core->{'obr_code'} = $result->{aliencode};

    return $result->{ndc};

}

sub load_medication_order_ndc {
    my ( $status_core, $site ) = @_;
    my $query =
      "SELECT TOP 1 * FROM frm where ndc <> '' and site = ? ORDER BY NEWID()";
    my $result = $dbh->select_row( $query, $site );

    $status_core->{'obr_test'} = $result->{brand};
    $status_core->{'obr_code'} = $result->{ndc};

    return $result->{ndc};

}

sub find_fdb_site {
    my $query =
"select * from org where status = 'A' and (select count(*) FROM frm where site = org.site) > 0";
    while ( defined( my $result = $dbh->select_rows($query) ) ) {
        my $org = IBEX::Org->new( $result->{site} );
        if (
            $org->org_options()->get_option(IBEX::OrgOptions::DRUG_DB_VENDOR) eq
            IBEX::OrgOptions::FDB )
        {
            return $result->{site};
        }
    }

    return;
}

sub load_options {
    return {
        'MEDSTATUS-ack-S' => {
            'val'   => 'ACK',
            'label' => 'Med Order Acknowledged',
            'size'  => '10'
        },
        'obxalias'         => {},
        'MEDSTATUS-hold-A' => {
            'val'   => 'HD',
            'label' => 'Med Order Held',
            'size'  => '10'
        },
        's2' => {
            'val'   => 'site_two',
            'label' => 'SiteID: 2',
            'size'  => '10'
        },
        'listener_reset_interval' => {
            'val'   => '01:00:00',
            'label' => '"Reset listener interval time"',
            'size'  => '10'
        },
        'alphapageaddress' => {
            'label' => 'List of email addresses for alpha page contact',
            'size'  => '100'
        },
        'listener_reset' => {
            'val'    => 'Y',
            'label'  => 'Reset listener',
            'select' => '|Y|N'
        },
        's3' => {
            'val'   => 'site_three',
            'label' => 'SiteID: 3',
            'size'  => '10'
        },
        'filterallowtypes' => {},
        'ntealias'         => {},
        'sendackresponse'  => {
            'val'    => 'Y',
            'label'  => 'Send Acknowlegement Response',
            'select' => 'Y|N'
        },
        'pulsemail' => {
            'val'    => 'Y',
            'label'  => 'Ibex sends pulsemail to physicians when results come',
            'select' => '|Y|N'
        },
        'MEDSTATUS-new-O' => {
            'val'   => 'NW',
            'label' => 'New Med Order',
            'size'  => '10'
        },
        's1' => {
            'val'   => 'TEST',
            'label' => 'SiteID: 1',
            'size'  => '10'
        },
        'mednumber' => {
            'val'    => 'FRM',
            'label'  => 'Medication code sent',
            'select' => 'NDC|FRM|FDB'
        },
        'tcpclient' => {},
        's4'        => {
            'val'   => 'site_four',
            'label' => 'SiteID: 4',
            'size'  => '10'
        },
        'MEDSTATUS-cancel-' => {
            'val'   => 'CA',
            'label' => 'Med Order Canceled',
            'size'  => '10'
        },
        'MEDSTATUS-give-D' => {
            'val'   => 'GV',
            'label' => 'Med Order Given',
            'size'  => '10'
        },
        'director3' => {
            'component' => '0',
            'val'       => 'stats',
            'segment'   => 'MSH',
            'label'     => 'Sending application MSH segment field 3 values',
            'size'      => '50',
            'field'     => '3'
        },
        'sort' =>
's1,s2,s3,s4,alphapageinterval,alphapageaddress,PHARMACY,mednumber,MEDSTATUS-new-O,MEDSTATUS-ack-S,MEDSTATUS-hold-A,MEDSTATUS-unhold-S,MEDSTATUS-give-D,MEDSTATUS-cancel-',
        'director3active' => {
            'val'    => 'N',
            'label'  => 'Enable MSH field 3 match',
            'select' => '|Y|N'
        },
        'alphapageinterval' => {
            'val'    => 'never',
            'label'  => 'Enables alpha page and delay message time in minutes',
            'select' => 'never|10|20|30|40|50|60'
        },
        'MEDSTATUS-unhold-S' => {
            'val'   => 'RL',
            'label' => 'Med Order Unheld',
            'size'  => '10'
        },
        'obralias'       => {},
        'MEDSTATUS-del-' => {
            'val'   => 'DL',
            'label' => 'Med Order Deleted',
            'size'  => '10'
        },
        'PHARMACY' => {
            'val'   => 'PYXIS',
            'label' => 'HL7 Message Flag for Pharmacy Orders',
            'size'  => '20'
        }
    };
}

