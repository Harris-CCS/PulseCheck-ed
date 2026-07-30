#===============================================================================
#
#         FILE:  IBEX_Drug_QuickListTab.t
#
#  DESCRIPTION:  This code tests the QuickListTab.pm module. It tests RX and
#                Med Svc. It also tests the 2 different ways of creating the
#                object.
#
#       AUTHOR:  Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
#      COMPANY:  PICIS, Inc.
#      VERSION:  1.0
#      CREATED:  3/10/2009 11:13:59 AM Central Daylight Time
#===============================================================================
use strict;

use Test::More 'no_plan';
use Test::Exception;

use_ok('TestMethods');
use_ok('IBEX::Drug::QuickListTab');
use_ok('IBEX::DB');
use_ok('File::Copy');

*IBEX::Utils::wlr = sub { return 1; };

my $SITE = 255;
my @users;
my $IDB = IBEX::DB->create();
while ( my $res = $IDB->select_rows( 'SELECT TOP 4 num FROM drs WHERE site = ? AND status = ?', $SITE, 'A' ) ) {
  push @users, $res->{'num'};
}

foreach my $type ('rx', 'med') {
  set_field('org', "site=$SITE", "${type}exactmatch", 'N');
  set_field('org', "site=$SITE", "${type}inpat", 'N');
  set_field('org', "site=$SITE", "${type}outpat", 'N');
  set_field('org', "site=$SITE", "${type}pyxis", 'N');
}

clean_up( 1, @users );

END { clean_up( 0, @users ); }

## create differnt size quicklists
my @ql_no_usage = (
                    {
                      brand    => 'Amoxicillin',
                      doseform => 'Capsule',
                      strength => '250 mg',
                      route    => 'Oral',
                      multum   => '1241',
                      ndc      => '63304065501',
                      dnum     => 'd00088',
                      dispense => '11',
                      qty      => '1',
                      unit     => 'tsp',
                      schedule => 'QID',
                      drugcat  => '224',
                      listcat  => '013',
                      usage    => 0
                    },
                    {
                      brand    => 'Anacin',
                      doseform => 'Tablet',
                      strength => '400 mg-32 mg',
                      route    => 'Oral',
                      multum   => '4946',
                      ndc      => '63736020035',
                      dnum     => 'd03449',
                      dispense => '1',
                      qty      => '12',
                      unit     => 'Tab',
                      schedule => '1-2x/D',
                      drugcat  => '63',
                      listcat  => '058',
                      usage    => 0
                    },
                    {
                      brand    => 'Vicodin',
                      doseform => 'Tablet',
                      strength => '500 mg-5 mg',
                      route    => 'Oral',
                      multum   => '452',
                      ndc      => '00247081912',
                      dnum     => 'd03428',
                      dispense => '1-2 tabs',
                      qty      => '20',
                      unit     => 'Tab',
                      schedule => 'QID',
                      drugcat  => '191',
                      listcat  => '058',
                      usage    => 0
                    },
                    {
                      brand    => 'Biaxin',
                      doseform => 'Tablet',
                      strength => '250 mg',
                      route    => 'Oral',
                      multum   => '1363',
                      ndc      => '54868382000',
                      dnum     => 'd00097',
                      dispense => '20',
                      qty      => '1',
                      unit     => 'Tab',
                      schedule => 'TID',
                      drugcat  => '304',
                      listcat  => '011',
                      usage    => 0
                    },
                    {
                      brand    => 'Effexor',
                      doseform => 'Tablet',
                      strength => '100 mg',
                      route    => 'Oral',
                      multum   => '3456',
                      ndc      => '00247152360',
                      dnum     => 'd03181',
                      dispense => '40',
                      qty      => '2',
                      unit     => 'Tab',
                      schedule => 'BID',
                      drugcat  => '308',
                      listcat  => '249',
                      usage    => 0
                    },
                    {
                      brand    => 'Zithromax',
                      doseform => 'Tablet',
                      strength => '250 mg',
                      route    => 'Oral',
                      multum   => '5977',
                      ndc      => '58864065530',
                      dnum     => 'd00091',
                      dispense => '1',
                      qty      => '6',
                      unit     => 'Tab',
                      schedule => 'BID',
                      drugcat  => '304',
                      listcat  => '011',
                      usage    => 0
                    },
                    {
                      brand    => 'Tylenol',
                      doseform => 'Tablet',
                      strength => '325 mg',
                      route    => 'Oral',
                      multum   => '3819',
                      ndc      => '50580050150',
                      dnum     => 'd00049',
                      dispense => '20',
                      qty      => '1',
                      unit     => 'Tab',
                      schedule => '1-4x/D',
                      drugcat  => '59',
                      listcat  => '058',
                      usage    => 0
                    },
                    {
                      brand    => 'Vicodin',
                      doseform => 'Tablet',
                      strength => '500 mg-5 mg',
                      route    => 'Oral',
                      multum   => '452',
                      ndc      => '00247081912',
                      dnum     => 'd03428',
                      dispense => '20',
                      qty      => '1',
                      unit     => 'Tab',
                      schedule => 'BID',
                      drugcat  => '191',
                      listcat  => '058',
                      usage    => 0
                    },
                    {
                      brand    => 'Percodan',
                      doseform => 'Tablet',
                      strength => '325 mg-4.5 mg-0.38 mg',
                      route    => 'Oral',
                      multum   => '414',
                      ndc      => '63481012170',
                      dnum     => 'd03432',
                      dispense => '50',
                      qty      => '2',
                      unit     => 'Tab',
                      schedule => 'BID,WM',
                      drugcat  => '191',
                      listcat  => '058',
                      usage    => 0
                    },
                    {
                      brand    => 'Codeine Phosphate',
                      doseform => 'Powder',
                      strength => 'phosphate 100%',
                      route    => 'Compounding',
                      multum   => '5539',
                      ndc      => '38779067940',
                      dnum     => 'd00012',
                      dispense => '11',
                      qty      => '1',
                      unit     => 'tsp',
                      schedule => '1-3x/D',
                      drugcat  => '60',
                      listcat  => '058',
                      usage    => 0
                    },
                    {
                      brand    => 'Zantac',
                      doseform => 'Solution',
                      strength => '1 mg/ml',
                      route    => 'Intravenous',
                      multum   => '2478',
                      ndc      => '00173044100',
                      dnum     => 'd00021',
                      dispense => '7',
                      qty      => '2',
                      unit     => 'tsp',
                      schedule => '1-2x/D',
                      drugcat  => '94',
                      listcat  => '087',
                      usage    => 0
                    },
                    {
                      brand    => '12 Hour Nasal',
                      doseform => 'Spray',
                      strength => '0.05%',
                      route    => 'Nasal',
                      multum   => '4399',
                      ndc      => '59390003618',
                      dnum     => 'd00772',
                      dispense => '11',
                      qty      => '1',
                      unit     => 'tsp',
                      schedule => '16x/D',
                      drugcat  => '246',
                      listcat  => '247',
                      usage    => 0
                    },
                    {
                      brand    => 'Biaxin XL',
                      doseform => 'Tablet, Extended Release',
                      strength => '500 mg',
                      route    => 'Oral',
                      multum   => '7205',
                      ndc      => '54868419100',
                      dnum     => 'd00097',
                      dispense => '11',
                      qty      => '1',
                      unit     => 'tsp',
                      schedule => '1-3x/D',
                      drugcat  => '304',
                      listcat  => '011',
                      usage    => 0
                    },
                    {
                      brand    => 'Coumadin',
                      doseform => 'Tablet',
                      strength => '10 mg',
                      route    => 'Oral',
                      multum   => '3622',
                      ndc      => '00247153430',
                      dnum     => 'd00022',
                      dispense => '11',
                      qty      => '1',
                      unit     => 'tsp',
                      schedule => '10x/D',
                      drugcat  => '262',
                      listcat  => '082',
                      usage    => 0
                    },
                    {
                      brand    => 'Invanz ADD-Vantage',
                      doseform => 'Powder For Injection',
                      strength => '1 gm',
                      route    => 'Injectable',
                      multum   => '8469',
                      ndc      => '00006384571',
                      dnum     => 'd04783',
                      dispense => '11',
                      qty      => '1',
                      unit     => 'tsp',
                      schedule => '12x/D',
                      drugcat  => '8',
                      listcat  => '001',
                      usage    => 0
                    }
                  );

my @ql_usage = (
                 {
                   brand    => 'Amoxicillin',
                   doseform => 'Capsule',
                   strength => '250 mg',
                   route    => 'Oral',
                   multum   => '1241',
                   ndc      => '63304065501',
                   dnum     => 'd00088',
                   dispense => '11',
                   qty      => '1',
                   unit     => 'tsp',
                   schedule => 'QID',
                   drugcat  => '224',
                   listcat  => '013',
                   usage    => 4
                 },
                 {
                   brand    => 'Anacin',
                   doseform => 'Tablet',
                   strength => '400 mg-32 mg',
                   route    => 'Oral',
                   multum   => '4946',
                   ndc      => '63736020035',
                   dnum     => 'd03449',
                   dispense => '1',
                   qty      => '12',
                   unit     => 'Tab',
                   schedule => '1-2x/D',
                   drugcat  => '63',
                   listcat  => '058',
                   usage    => 6
                 },
                 {
                   brand    => 'Vicodin',
                   doseform => 'Tablet',
                   strength => '500 mg-5 mg',
                   route    => 'Oral',
                   multum   => '452',
                   ndc      => '00247081912',
                   dnum     => 'd03428',
                   dispense => '1-2 tabs',
                   qty      => '20',
                   unit     => 'Tab',
                   schedule => 'QID',
                   drugcat  => '191',
                   listcat  => '058',
                   usage    => 6
                 },
                 {
                   brand    => 'Biaxin',
                   doseform => 'Tablet',
                   strength => '250 mg',
                   route    => 'Oral',
                   multum   => '1363',
                   ndc      => '54868382000',
                   dnum     => 'd00097',
                   dispense => '20',
                   qty      => '1',
                   unit     => 'Tab',
                   schedule => 'TID',
                   drugcat  => '304',
                   listcat  => '011',
                   usage    => 6
                 },
                 {
                   brand    => 'Effexor',
                   doseform => 'Tablet',
                   strength => '100 mg',
                   route    => 'Oral',
                   multum   => '3456',
                   ndc      => '00247152360',
                   dnum     => 'd03181',
                   dispense => '40',
                   qty      => '2',
                   unit     => 'Tab',
                   schedule => 'BID',
                   drugcat  => '308',
                   listcat  => '249',
                   usage    => 6
                 },
                 {
                   brand    => 'Zithromax',
                   doseform => 'Tablet',
                   strength => '250 mg',
                   route    => 'Oral',
                   multum   => '5977',
                   ndc      => '58864065530',
                   dnum     => 'd00091',
                   dispense => '1',
                   qty      => '6',
                   unit     => 'Tab',
                   schedule => 'BID',
                   drugcat  => '304',
                   listcat  => '011',
                   usage    => 6
                 },
                 {
                   brand    => 'Tylenol',
                   doseform => 'Tablet',
                   strength => '325 mg',
                   route    => 'Oral',
                   multum   => '3819',
                   ndc      => '50580050150',
                   dnum     => 'd00049',
                   dispense => '20',
                   qty      => '1',
                   unit     => 'Tab',
                   schedule => '1-4x/D',
                   drugcat  => '59',
                   listcat  => '058',
                   usage    => 5
                 },
                 {
                   brand    => 'Vicodin',
                   doseform => 'Tablet',
                   strength => '500 mg-5 mg',
                   route    => 'Oral',
                   multum   => '452',
                   ndc      => '00247081912',
                   dnum     => 'd03428',
                   dispense => '20',
                   qty      => '1',
                   unit     => 'Tab',
                   schedule => 'BID',
                   drugcat  => '191',
                   listcat  => '058',
                   usage    => 5
                 },
                 {
                   brand    => 'Percodan',
                   doseform => 'Tablet',
                   strength => '325 mg-4.5 mg-0.38 mg',
                   route    => 'Oral',
                   multum   => '414',
                   ndc      => '63481012170',
                   dnum     => 'd03432',
                   dispense => '50',
                   qty      => '2',
                   unit     => 'Tab',
                   schedule => 'BID,WM',
                   drugcat  => '191',
                   listcat  => '058',
                   usage    => 5
                 },
                 {
                   brand    => 'Codeine Phosphate',
                   doseform => 'Powder',
                   strength => 'phosphate 100%',
                   route    => 'Compounding',
                   multum   => '5539',
                   ndc      => '38779067940',
                   dnum     => 'd00012',
                   dispense => '11',
                   qty      => '1',
                   unit     => 'tsp',
                   schedule => '1-3x/D',
                   drugcat  => '60',
                   listcat  => '058',
                   usage    => 5
                 },
                 {
                   brand    => 'Zantac',
                   doseform => 'Solution',
                   strength => '1 mg/ml',
                   route    => 'Intravenous',
                   multum   => '2478',
                   ndc      => '00173044100',
                   dnum     => 'd00021',
                   dispense => '7',
                   qty      => '2',
                   unit     => 'tsp',
                   schedule => '1-2x/D',
                   drugcat  => '94',
                   listcat  => '087',
                   usage    => 5
                 },
                 {
                   brand    => '12 Hour Nasal',
                   doseform => 'Spray',
                   strength => '0.05%',
                   route    => 'Nasal',
                   multum   => '4399',
                   ndc      => '59390003618',
                   dnum     => 'd00772',
                   dispense => '11',
                   qty      => '1',
                   unit     => 'tsp',
                   schedule => '16x/D',
                   drugcat  => '246',
                   listcat  => '247',
                   usage    => 5
                 },
                 {
                   brand    => 'Biaxin XL',
                   doseform => 'Tablet, Extended Release',
                   strength => '500 mg',
                   route    => 'Oral',
                   multum   => '7205',
                   ndc      => '54868419100',
                   dnum     => 'd00097',
                   dispense => '11',
                   qty      => '1',
                   unit     => 'tsp',
                   schedule => '1-3x/D',
                   drugcat  => '304',
                   listcat  => '011',
                   usage    => 5
                 },
                 {
                   brand    => 'Coumadin',
                   doseform => 'Tablet',
                   strength => '10 mg',
                   route    => 'Oral',
                   multum   => '3622',
                   ndc      => '00247153430',
                   dnum     => 'd00022',
                   dispense => '11',
                   qty      => '1',
                   unit     => 'tsp',
                   schedule => '10x/D',
                   drugcat  => '262',
                   listcat  => '082',
                   usage    => 5
                 },
                 {
                   brand    => 'Invanz ADD-Vantage',
                   doseform => 'Powder For Injection',
                   strength => '1 gm',
                   route    => 'Injectable',
                   multum   => '8469',
                   ndc      => '00006384571',
                   dnum     => 'd04783',
                   dispense => '11',
                   qty      => '1',
                   unit     => 'tsp',
                   schedule => '12x/D',
                   drugcat  => '8',
                   listcat  => '001',
                   usage    => 5
                 }
               );

## make sure we have a good set of users
my( $big_ql, $small_ql, $most_used_big_ql, $most_used_small_ql );
foreach my $user (@users) {
  if ( !$big_ql && !$small_ql && !$most_used_big_ql && !$most_used_small_ql ) {
    foreach ( 1 .. 20 ) {
      foreach my $data (@ql_no_usage) {
        $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
          VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          $SITE,             $user,          'P',             $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
          $data->{'multum'}, $data->{'ndc'}, $data->{'dnum'}, $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
          $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                     );

        $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
          VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          $SITE,             $user,          'M',             $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
          $data->{'multum'}, $data->{'ndc'}, $data->{'dnum'}, $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
          $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                     );
      }
    }

    $big_ql = $user;
  }
  elsif ( $big_ql && !$small_ql && !$most_used_big_ql && !$most_used_small_ql ) {
    foreach my $data (@ql_no_usage) {
      $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
         VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        $SITE,               $user,              'P',                $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
        $data->{'multum'},   $data->{'ndc'},     $data->{'dnum'},    $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
        $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                   );

      $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
         VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        $SITE,               $user,              'M',                $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
        $data->{'multum'},   $data->{'ndc'},     $data->{'dnum'},    $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
        $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                   );
    }

    $small_ql = $user;
  }
  elsif ( $big_ql && $small_ql && !$most_used_big_ql && !$most_used_small_ql ) {
    foreach ( 1 .. 20 ) {
      foreach my $data (@ql_usage) {
        $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
          VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          $SITE,             $user,          'P',             $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
          $data->{'multum'}, $data->{'ndc'}, $data->{'dnum'}, $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
          $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                     );

        $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
          VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          $SITE,             $user,          'M',             $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
          $data->{'multum'}, $data->{'ndc'}, $data->{'dnum'}, $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
          $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                     );
      }
    }

    $most_used_big_ql = $user;
  }
  elsif ( $big_ql && $small_ql && $most_used_big_ql && !$most_used_small_ql ) {
    foreach my $data (@ql_usage) {
      $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
         VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        $SITE,               $user,              'P',                $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
        $data->{'multum'},   $data->{'ndc'},     $data->{'dnum'},    $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
        $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                   );

      $IDB->execute(
'INSERT INTO rxl (site, usr, type, brand, doseform, strength, route, multum, ndc, dnum, dispense, qty, unit, schedule, drugcat, listcat, usage)
         VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        $SITE,               $user,              'M',                $data->{'brand'},    $data->{'doseform'}, $data->{'strength'}, $data->{'route'},
        $data->{'multum'},   $data->{'ndc'},     $data->{'dnum'},    $data->{'dispense'}, $data->{'qty'},      $data->{'unit'},
        $data->{'schedule'}, $data->{'drugcat'}, $data->{'listcat'}, $data->{'usage'}
                   );
    }

    $most_used_small_ql = $user;
  }
}

my $IBEX = $IDB->select_row( 'SELECT TOP 1 ibex FROM pat WHERE site = ?', $SITE )->{'ibex'};

my $root = $IDB->select_row( 'SELECT root FROM org WHERE site = ?', 1 )->{'root'};
## check to see if a dtfl.txt exists
my $dtfl       = "${root}inc\\$SITE\\dtfl.txt";
my $saved_dtfl = "${root}inc\\$SITE\\dtfl.txt_saved";
move( $dtfl, $saved_dtfl ) if -e $dtfl;

## check to see if a fatal.log exists
my $fatal       = "${root}root\\fatal.log";
my $saved_fatal = "${root}root\\fatal.log_saved";
move( $fatal, $saved_fatal ) if -e $fatal;

my %med_svc_rx;
foreach my $limit ( ( 10, 1000 ) ) {
  foreach my $user (@users) {
    diag($user);
    ## set limits
    $IDB->execute( 'UPDATE drs SET ms_ql_user_limit = ?, rx_ql_user_limit = ? WHERE num = ?', $limit, $limit, $user );

    my $original_shw = $IDB->select_row( 'SELECT shw FROM drs WHERE num=?', $user )->{'shw'};

    ##change the tab type to alpha
    $IDB->execute( "UPDATE drs SET shw = SUBSTRING(shw, 1, 28) + 'AA' + SUBSTRING(shw, 31, LEN(shw)) WHERE num = ?", $user );

    %med_svc_rx = (
                    user               => $user,
                    site               => $SITE,
                    ql_type            => '',
                    ibex               => $IBEX,
                    db                 => '',
                    big_ql             => $big_ql,
                    small_ql           => $small_ql,
                    most_used_big_ql   => $most_used_big_ql,
                    most_used_small_ql => $most_used_small_ql
                  );

    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'P', '',   \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', '',   \%med_svc_rx );
    test_tabs( $limit, '',  '',   \%med_svc_rx );
    
    ## test for invalid site
    $med_svc_rx{'site'} = 9999;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'site'} = 0;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'site'} = 256;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'site'} = $SITE;

    ## test for invalid user
    $med_svc_rx{'user'} = 'ABC';
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'user'} = $user;

    ## test for inavlid ibex number
    $med_svc_rx{'ibex'} = 123456789123456;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'ibex'} = $IBEX;

    ##change the tab type to category
    $IDB->execute( "UPDATE drs SET shw = SUBSTRING(shw, 1, 28) + 'CC' + SUBSTRING(shw, 31, LEN(shw)) WHERE num = ?", $user );

    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'P', '',   \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', '',   \%med_svc_rx );
    test_tabs( $limit, '',  '',   \%med_svc_rx );

    ## test for invalid site
    $med_svc_rx{'site'} = 9999;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'site'} = 0;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    $med_svc_rx{'site'} = 256;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );

    ## test for invalid user
    $med_svc_rx{'user'} = 'ABC';
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );
    ## test for inavlid ibex number
    $med_svc_rx{'ibex'} = 123456789123456;
    test_tabs( $limit, 'P', $IDB, \%med_svc_rx );
    test_tabs( $limit, 'M', $IDB, \%med_svc_rx );

    $IDB->execute( "UPDATE drs SET shw=? WHERE num=?", $original_shw, $user );
  }
}

################################################################################
##
##  Subname: test_tabs
##
##  Parameter(s): $page    - type of page 'M' = Med SVC, 'P' = RX
##                $db      - database handle
##                $options - if a hash ref is being passed
##
##  Return(s): N/A
##
##  Description: main routine that tests the QuickListTab.pm for either alpha
##               or catigory.
##
################################################################################
sub test_tabs {
  my $limit   = shift;
  my $page    = shift;
  my $db      = shift;
  my $options = shift;
  $options->{'ql_type'} = $page;
  $options->{'db'}      = $db;

  my( $ql_type, $show_most_used );
  if ( $options->{'big_ql'} eq $options->{'user'} ) {
    $ql_type = '(large quick list - no most used)';
  }
  elsif ( $options->{'small_ql'} eq $options->{'user'} ) {
    $ql_type = '(small quick list - no most used)';
  }
  elsif ( $options->{'most_used_big_ql'} eq $options->{'user'} ) {
    $ql_type = '(large quick list - most used)';
    $show_most_used = 1 if $limit == 10;
  }
  elsif ( $options->{'most_used_small_ql'} eq $options->{'user'} ) {
    $ql_type = '(small quick list - most used)';
    $show_most_used = 1 if $limit == 10;
  }

  my $text = $page eq 'M' ? 'Med SVC' : 'RX';

  my $type = $IDB->select_row( 'SELECT SUBSTRING(shw, 29, 2) AS type FROM drs WHERE num = ?', $options->{'user'} )->{'type'};
  if ( $type eq 'CC' ) {
    is( $type, 'CC', "running test for categories for user $options->{'user'}$ql_type $type" );
  }
  elsif ( $type eq 'AA' ) {
    is( $type, 'AA', "running test for alpha for user $options->{'user'}$ql_type $type" );
  }

  ## create obj with new only for RX/Med SVC
  my( $obj, $obj_new_only, $tabs_new_only, $current_tab, $selected_tab, $do_grouping, %checklist, @tab_selects );

  ok( $obj_new_only = IBEX::Drug::QuickListTab->new(), 'can create object calling new(passing in no arguments) for RX IBEX::Drug::QuickListTab' );

  isa_ok( $obj_new_only, 'IBEX::Drug::QuickListTab', "object $obj_new_only for $text" );

  if (
       $options->{'site'} !~ /^\d{1,3}$/ ||
       $options->{'site'} < 1 ||
       $options->{'site'} > 255 ||
       $options->{'user'} eq 'ABC' ||
       $options->{'ibex'} == 123456789123456 ||
       ( $options->{'ql_type'} ne 'P' &&
         $options->{'ql_type'} ne 'M' )
    ) {
    dies_ok( sub { $obj_new_only->init($options) }, "$options->{'ql_type'} can't initialize by passing a hash ref to init method with a bad site id or quick list type" ) or exit;
  }
  else {
    $obj_new_only->init($options);

    if ( exists $obj_new_only->{'user'} &&
         exists $obj_new_only->{'site'} &&
         exists $obj_new_only->{'db'} &&
         exists $obj_new_only->{'shw'} &&
         exists $obj_new_only->{'cat_alpha'} &&
         exists $obj_new_only->{'limit'} &&
         exists $obj_new_only->{'rxcatcs'} &&
         exists $obj_new_only->{'tabs'} ) {
      ok( 1, "'IBEX::Drug::QuickListTab' object initialized using init method and passing a hash ref for $text" );
    }
    else {
      ok( 0, "'IBEX::Drug::QuickListTab' object initialized using init method and passing a hash ref for $text" );
    }
  }

  ## create a new object by calling new  and init for RX/Med SVC
  if (
       $options->{'site'} !~ /^\d{1,3}$/ ||
       $options->{'site'} < 1 ||
       $options->{'site'} > 255 ||
       $options->{'user'} eq 'ABC' ||
       $options->{'ibex'} == 123456789123456 ||
       ( $options->{'ql_type'} ne 'P' &&
         $options->{'ql_type'} ne 'M' )
    ) {
    dies_ok( sub { $obj = IBEX::Drug::QuickListTab->new($options) },
             "can't create object by passing a hash ref to new method with a bad site id or quick list type" );
  }
  else {
    ok( $obj = IBEX::Drug::QuickListTab->new($options),
        "can create object calling new and passing in has ref for $text IBEX::Drug::QuickListTab" );

    isa_ok( $obj, 'IBEX::Drug::QuickListTab', "object $obj for $text" );

    if ( exists $obj->{'user'} &&
         exists $obj->{'site'} &&
         exists $obj->{'db'} &&
         exists $obj->{'shw'} &&
         exists $obj->{'cat_alpha'} &&
         exists $obj->{'limit'} &&
         exists $obj->{'rxcatcs'} &&
         exists $obj->{'tabs'} ) {
      ok( 1, "'IBEX::Drug::QuickListTab' object created using new and passing in hash ref for $text" );
    }
    else {
      ok( 0, "'IBEX::Drug::QuickListTab' object created using new and passing in hash ref for $text" );
    }

    ## get_tabs and _data_error methods
    ( $tabs_new_only, $do_grouping, @tab_selects ) = $obj_new_only->get_tabs( \$selected_tab, \%checklist );
    isa_ok( $tabs_new_only, ref [], "can call get_tabs() for $text" );

    find_tab_by_label(IBEX::Drug::QuickListTab::MOST_USED(), @tab_selects) if $show_most_used;
    find_tab_by_label(IBEX::Drug::QuickListTab::QUICK_LIST(), @tab_selects) if $obj_new_only->{'med_count'} <= $limit;

    ( $current_tab, $do_grouping, @tab_selects ) = $obj->get_tabs( \$selected_tab, \%checklist );
    isa_ok( $current_tab, ref [], "can call get_tabs() for $text" );
    find_tab_by_label(IBEX::Drug::QuickListTab::MOST_USED(), @tab_selects) if $show_most_used;
    find_tab_by_label(IBEX::Drug::QuickListTab::QUICK_LIST(), @tab_selects) if $obj_new_only->{'med_count'} <= $limit;

    ok( $obj->_data_error(),          "can call _data_error() for $text" );
    ok( $obj_new_only->_data_error(), "can call _data_error() for $text" );
  }

  ## create obj with new only for RX/Med SVC
  ok( $obj_new_only = IBEX::Drug::QuickListTab->new(), 'can create object by calling new with no arguments for RX IBEX::Drug::QuickListTab' );

  isa_ok( $obj_new_only, 'IBEX::Drug::QuickListTab', "object $obj_new_only for $text" );

  if (
       $options->{'site'} !~ /^\d{1,3}$/ ||
       $options->{'site'} < 1 ||
       $options->{'site'} > 255 ||
       $options->{'user'} eq 'ABC' ||
       $options->{'ibex'} == 123456789123456 ||
       ( $options->{'ql_type'} ne 'P' &&
         $options->{'ql_type'} ne 'M' )
    ) {
    dies_ok( sub { $obj_new_only->init( %{$options} ) }, "can't initialize by passing a hash to init method with a bad site id or quick list type" );
  }
  else {
    $obj_new_only->init( %{$options} );

    if ( exists $obj_new_only->{'user'} &&
         exists $obj_new_only->{'site'} &&
         exists $obj_new_only->{'db'} &&
         exists $obj_new_only->{'shw'} &&
         exists $obj_new_only->{'cat_alpha'} &&
         exists $obj_new_only->{'limit'} &&
         exists $obj_new_only->{'rxcatcs'} &&
         exists $obj_new_only->{'tabs'} ) {
      ok( 1, "'IBEX::Drug::QuickListTab' object initialized using init method passing in no arguments for $text" );
    }
    else {
      ok( 0, "'IBEX::Drug::QuickListTab' object initialized using init method passing in no arguments for $text" );
    }
  }

  ## create a new object by calling new and init for RX/Med SVC
  if (
       $options->{'site'} !~ /^\d{1,3}$/ ||
       $options->{'site'} < 1 ||
       $options->{'site'} > 255 ||
       $options->{'user'} eq 'ABC' ||
       $options->{'ibex'} == 123456789123456 ||
       ( $options->{'ql_type'} ne 'P' &&
         $options->{'ql_type'} ne 'M' )
    ) {
    dies_ok( sub { $obj = IBEX::Drug::QuickListTab->new( %{$options} ) },
             "can create object without initializing for $text IBEX::Drug::QuickListTab" );
  }
  else {
    ok( $obj = IBEX::Drug::QuickListTab->new( %{$options} ),
        "can create object by calling new passing in a hash for $text IBEX::Drug::QuickListTab" );

    isa_ok( $obj, 'IBEX::Drug::QuickListTab', "object $obj for $text" );

    if ( exists $obj->{'user'} &&
         exists $obj->{'site'} &&
         exists $obj->{'db'} &&
         exists $obj->{'shw'} &&
         exists $obj->{'cat_alpha'} &&
         exists $obj->{'limit'} &&
         exists $obj->{'rxcatcs'} &&
         exists $obj->{'tabs'} ) {
      ok( 1, "'IBEX::Drug::QuickListTab' object created using new passing in a hash for $text" );
    }
    else {
      ok( 0, "'IBEX::Drug::QuickListTab' object created using new passing in a hash for $text" );
    }

    ## get_tabs and _data_error methods
    ( $tabs_new_only, $do_grouping, @tab_selects ) = $obj_new_only->get_tabs( \$selected_tab, \%checklist );
    isa_ok( $tabs_new_only, ref [], "can call get_tabs() using new only to create object(passing a hash) for $text" );
    find_tab_by_label(IBEX::Drug::QuickListTab::MOST_USED(), @tab_selects) if $show_most_used;
    find_tab_by_label(IBEX::Drug::QuickListTab::QUICK_LIST(), @tab_selects) if $obj_new_only->{'med_count'} <= $limit;

    ( $current_tab, $do_grouping, @tab_selects ) = $obj->get_tabs( \$selected_tab, \%checklist );
    isa_ok( $current_tab, ref [], "can call get_tabs() using new and init to create object(passing a hash) for $text" );
    find_tab_by_label(IBEX::Drug::QuickListTab::MOST_USED(), @tab_selects) if $show_most_used;
    find_tab_by_label(IBEX::Drug::QuickListTab::QUICK_LIST(), @tab_selects) if $obj_new_only->{'med_count'} <= $limit;

    ok( $obj->_data_error(),          "can call _data_error() for $text" );
    ok( $obj_new_only->_data_error(), "can call _data_error() for $text" );
  }

  return;
}

#################################################################################
##
##  Subname: clean_up
##
##  Input: 0 - flag not to delete dtfl.txt and fatal.log files
##         1 - list of users
##
##  Return: N/A
##
##  Description: removes entries created for this test and also removes dtfl.txt
##               and fatal.log files.
##
################################################################################
sub clean_up {
  my( $dont_delete, @users ) = @_;

  foreach (@users) {
    $IDB->execute( 'DELETE FROM rxl WHERE usr = ? AND type IN(?, ?)', $_, 'M', 'P' );
  }

  unless ($dont_delete) {
    ## remove the dtfl that was created when test bad sql and move
    unlink $dtfl;
    move( $saved_dtfl, $dtfl ) if -e $saved_dtfl;

    ## remove the fatal that was created when test bad sql and move
    unlink $fatal;
    move( $saved_fatal, $fatal ) if -e $saved_fatal;
  }

  return;
}


sub find_tab_by_label {
  my $label = shift;
  my @tabs = @_;
  
  my $has_tab = 0;
  foreach my $tab (@tabs) {
    if ($tab->{'label'} eq $label) {
      $has_tab = 1;
      last;
    }
  }
  ok($has_tab, "'$label' tab created"); 
  return;
}