# Automated tests for the IBEX::DrugDB::Multum module
use strict;

use Test::More 'no_plan';
use TestMethods;
use Data::Dumper;

use_ok('IBEX::DrugDB');
use_ok('IBEX::Org');

my $DB = IBEX::DB->create();
my $SITE = 255;
my $IBEX = IBEX::Time::timestamp();

END {
  $DB->execute('DELETE FROM ibex..alg_picklist WHERE site=?', $SITE ); 
  $DB->execute('DELETE FROM ibex..med_picklist WHERE site=?', $SITE ); 
  $DB->execute('DELETE FROM ibex..frm WHERE site=?', $SITE ); 
}

$DB->execute('DELETE FROM ibex..alg_picklist WHERE site=?', $SITE ); 
$DB->execute('INSERT INTO ibex..alg_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, 0, 0, '1', '2', '3', 'Bactrim', 'd00124', 'Bactrim', 'alt', 'Parent name', 'Parent id', 'd00124', 'mnemonic'); 
$DB->execute('INSERT INTO ibex..alg_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, 0, 0, 'r', 's', 'S', 'Tylenol', 'd00049', 'Tylenol', 'a', 'p', 'i', 'd00049', 'm'); 
$DB->execute('INSERT INTO ibex..alg_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, 0, 0, '', '', '', '', '', 'acetaminophen', '', '', '', 'd00049', ''); 

$DB->execute('DELETE FROM ibex..med_picklist WHERE site=?', $SITE ); 
$DB->execute('INSERT INTO ibex..med_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, '1', '2', '3', '4', 'd00049', 'Bactrim oral', 'alt', 'Bactrim', '00004005001', 'mnemonic'); 
$DB->execute('INSERT INTO ibex..med_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, '5', '6', '7', '8', 'd00049', 'Bactrim liquid', 'alt1', 'Bactrim', '00004005002', 'mnemonic1'); 

$DB->execute('DELETE FROM ibex..frm WHERE site=?', $SITE ); 
$DB->execute('INSERT INTO ibex..frm(site,ndc,brand,multum,svc,aliencode,usradd,dateadd) VALUES (?,?,?,?,?,?,?,?)', $SITE,'99999999999', 'Tylenol-frm', 121212, '', '',0,''); 

my $OPTS = $DB->select_row("SELECT opts FROM org WHERE site=?", $SITE)->{'opts'};
substr( $OPTS, 54, 1 ) = 'M';
set_field(
  'org',
  "site=$SITE",
  {
    'opts' => $OPTS,
  }
);

my $org = IBEX::Org->new(get_test_site($SITE));

my $drug_db = test_object('IBEX::DrugDB', $org);

is ( $drug_db->database_name(), 'vantagerx', 'Site is set to Multum' );

my ( $info, @info );


##          check_if_drug_is_obsolete

##          check_picklist_alt_name
$info = $drug_db->check_picklist_alt_name ( 'XXX' );
ok ( ! $info, 'check_picklist_alt_name returned nothing for (XXX)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol' );
is ( $info, 'Tylenol', 'check_picklist_alt_name returned (Tylenol)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol Caplet' );
is ( $info, 'Tylenol Caplet', 'check_picklist_alt_name returned (Tylenol Caplet)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol 325 mg oral tablet' );
is ( $info, 'Tylenol 325 mg oral tablet', 'check_picklist_alt_name returned (Tylenol 325 mg oral tablet)' );


$info = $drug_db->check_picklist_alg_name_id ( 'XXX', 'xxx' );
ok ( ! $info, 'check_picklist_alg_name_id returned nothing for (XXX/xxx)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Tylenol', 'xxx' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (Tylenol/xxx)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Tylenol', 'd00049' );
is ( $info, 'Tylenol', 'check_picklist_alg_name_id returned (Tylenol/d00049)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex Allergy Sinus', 'xxx' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (Comtrex Allergy Sinus/xxx)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex Allergy Sinus', 'd03320' );
is ( $info, 'Comtrex Allergy Sinus', 'check_picklist_alg_name_id returned (Comtrex Allergy Sinus) for (d03320)' );


$info = $drug_db->check_picklist_med_name_id ( 'XXX', 'xxx' );
ok ( ! $info, 'check_picklist_med_name_id returned nothing for (XXX/xxx)' );
$info = $drug_db->check_picklist_med_name_id ( 'Tylenol', 'xxx' );
ok( ! $info,  'check_picklist_med_name_id returned nothing for (Tylenol/xxx)' );
$info = $drug_db->check_picklist_med_name_id ( 'Tylenol', 'd00049' );
is ( $info, 'Tylenol', 'check_picklist_med_name_id returned (Tylenol/d00049)' );
$info = $drug_db->check_picklist_med_name_id ( 'Comtrex Allergy Sinus', 'xxx' );
ok( ! $info,  'check_picklist_med_name_id returned nothing for (Comtrex Allergy Sinus/xxx)' );
$info = $drug_db->check_picklist_med_name_id ( 'Comtrex Allergy Sinus', 'd03320' );
is ( $info, 'Comtrex Allergy Sinus', 'check_picklist_med_name_id returned (Comtrex Allergy Sinus) for (d03320)' );


##          database_name


@info = $drug_db->get_allergies(
  [3],
  {}
);
ok ( scalar @info >= 119, 'get_allergies returned '.(scalar @info).' values  for class (3) - no checklist' );
is ( $info[0]->{'class'}, 3, 'get_allergies returned class (3)' );
ok ( exists $info[0]->{'name'}, 'get_allergies name field exists' );
ok ( exists $info[0]->{'drug'}, 'get_allergies drug field exists' );

@info = $drug_db->get_allergies(
  [5],
  {}
);
is ( scalar @info, 12, 'get_allergies returned 12 values  for class (5) - no checklist' );

@info = $drug_db->get_allergies(
  [3,5],
  {}
);
ok ( scalar @info >= 131, 'get_allergies returned '.(scalar @info).' values for class (3,5) - no checklist' );

@info = $drug_db->get_allergies(
  [3],
  { 'd03864' => {} }
);
is ( scalar @info, 3, 'get_allergies returned 3 values  for class (3) - checklist (d03864)' );
is ( $info[0]->{'class'}, 3,              'get_allergies returned class (3)' );
ok ( grep ( { $_->{'name'} eq 'glimepiride' } @info) ,     'name (glimepiride) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'd03864' } @info) ,          'drug (d03864) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'd05674' } @info) ,          'drug (d05674) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'd05856' } @info) ,          'drug (d03864) is an allergy' );

@info = $drug_db->get_allergies(
  [3],
  { 'd03864' => {},
    'd00049' => {}
  }
);
is ( scalar @info, 3, 'get_allergies returned 3 values  for class (3) - checklist (d03864,d00049)' );
is ( $info[0]->{'class'}, 3, 'get_allergies returned class (3)' );
ok ( !grep ( { $_->{'drug'} eq 'd00049' } @info) , 'no allergies for drug (d00049) is an allergy' );


@info = $drug_db->get_allergies(
  [3],
  { 'd03864' => {},
    'd00049' => {},
    'd05543' => {}
  }
);
is ( scalar @info, 4, 'get_allergies returned 3 values for class (3) - checklist (d03864,d05543,d00049)' );
ok ( grep ( { $_->{'name'} eq 'glimepiride' } @info) ,     'name (glimepiride) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'd03864' } @info) ,          'drug (d03864) is an allergy' );
ok ( grep ( { $_->{'name'} eq 'dapsone topical' } @info) , 'name (dapsone topical) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'd05543' } @info) ,          'drug (d05543) is an allergy' );
ok ( ! grep ( { $_->{'drug'} eq 'd00049' } @info) ,          'drug (d00049) is NOT an allergy' );

@info = $drug_db->get_allergies(
  [3,5],
  { 'd03864' => {},
    'd00049' => {},
    'd05543' => {}
  }
);
is ( scalar @info, 4, 'get_allergies returned 4 values  for class (3,5) - checklist (d03864,d05543,d00049)' );

@info = $drug_db->get_allergies(
  [3,5],
  { 'd00012' => { 'd03423' => 1},
    'd00049' => { 'd03423' => 1},
    'd05543' => {},
  }
);
is ( scalar @info, 1, 'get_allergies 1 returned  values  for class (3,5) - checklist (d03423,d00012,d00049,d05543)' );
is ( $info[0]->{'class'}, 3,                 'get_allergies returned class (3)' );
is ( $info[0]->{'drug'},  'd05543',          'get_allergies returned class (d05543)' );
is ( $info[0]->{'name'},  'dapsone topical', 'get_allergies returned class (dapsone topical)' );

@info = $drug_db->get_allergies(
  [3,5],
    { 'd00090' => {}
  }
);
is ( scalar @info, 0, 'get_allergies returned 3,5 values  for class (3,5) - checklist (d00090) no allergies' );


##          get_allergy_category_name


@info = $drug_db->get_allergy_class_by_category(12);
is ( scalar @info, 1, 'get_allergy_class_by_drug returned 1 value' );
is ( $info[0], 3, 'get_allergy_class_by_drug returned a 1' );


@info = $drug_db->get_allergy_class_by_drug('d07049');
is ( scalar @info, 1, 'get_allergy_class_by_drug returned 1 value' );
is ( $info[0], 1, 'get_allergy_class_by_drug returned a 1' );


@info = $drug_db->get_allergy_intolerances(
  [ 'd00049' ],
  []
);
ok ( scalar @info >= 728, 'get_allergy_intolerances returned '.(scalar @info).' values  for drug (d00049)' );
is ( $info[0]->{'cdrug'}, 'd00049', 'get_allergy_intolerances returned cdrug (d00049)' );
ok ( exists $info[0]->{'name'}, 'get_allergy_intolerances name field exists' );
ok ( exists $info[0]->{'drug'}, 'get_allergy_intolerances drug field exists' );

@info = $drug_db->get_allergy_intolerances(
  [ 'd00049' ],
  [ 'd03459' ]
);
is ( scalar @info, 21, 'get_allergy_intolerances returned 21 values  for drug (d00049) / checklist' );


$info = $drug_db->get_allergy_parent_info ('d00049');
is ( $info->{'drug'},        'd00049', 'get_allergy_parent_info returned cdrug (d00049)' );
is ( $info->{'med_drug_id'}, 'd00049', 'get_allergy_parent_info returned med_drug_id (d00049)' );
is ( $info->{'alg_drug_id'}, 'd00049', 'get_allergy_parent_info returned alg_drug_id (d00049)' );


##          get_alternate_ndcs
@info = $drug_db->get_alternate_ndcs ( '00300304613' );
ok ( scalar @info > 0, 'get_alternate_ndcs returned info' );
ok ( ! grep ( { $_->{'obsolete'} eq 'Y' }  @info ), 'get_alternate_ndcs returned no obsoletes' );


##          get_basic_drug_info


##          get_basic_drug_info_by_rxcui


##          get_categories


@info = $drug_db->get_components('d00144');
is ( scalar @info, 1, 'get_components returned 1 values for (d00144)' );
is ( $info[0], 'd00144', 'get_components returned (d00012)' );
@info = $drug_db->get_components('d03423');
is ( scalar @info, 3, 'get_components returned 3 values for (d03423)' );
ok ( grep ( { $_ eq 'd03423' }  @info ), 'get_components returned (d03423)' );
ok ( grep ( { $_ eq 'd00049' }  @info ), 'get_components returned (d00049)' );
ok ( grep ( { $_ eq 'd00012' }  @info ), 'get_components returned (d00012)' );
@info = $drug_db->get_components('d00144','d03423');
is ( scalar @info, 4, 'get_components returned 4 values (d00144,d03423)' );


@info = @{ $drug_db->get_component_info('d00049') };
is ( scalar @info, 1, 'get_component_info returned 1 values' );
is ( $info[0]->{'drug'}, 'd00049', 'get_component_info returned drug (d00049)' );
is ( $info[0]->{'cdrug'}, 'd00049', 'get_component_info returned cdrug (d00049)' );
is ( $info[0]->{'name'}, 'acetaminophen', 'get_component_info returned name (acetaminophen)' );
@info = @{ $drug_db->get_component_info('d03423') };
is ( scalar @info, 2, 'get_component_info returned 2 values' );
is ( $info[0]->{'drug'},  'd03423',  'get_component_info [0] returned drug (d03423)' );
is ( $info[0]->{'cdrug'}, 'd00012',  'get_component_info [0] returned cdrug (d00012)' );
is ( $info[0]->{'name'},  'codeine', 'get_component_info [0] returned name (codeine)' );
is ( $info[1]->{'drug'},  'd03423',  'get_component_info returned [1] drug  (d03423)' );
is ( $info[1]->{'cdrug'}, 'd00049',  'get_component_info returned [1] cdrug (d00049)' );
is ( $info[1]->{'name'},  'acetaminophen', 'get_component_info returned [1] name  (acetaminophen)' );
@info = @{ $drug_db->get_component_info('d03423','d00049') };
is ( scalar @info, 3, 'get_component_info returned 3 values' );
ok ( grep ( { $_->{'drug'} eq  'd03423' }  @info ),  'get_component_info [0] returned drug (d03423)' );
ok ( grep ( { $_->{'drug'} eq  'd00049' }  @info ),  'get_component_info returned [2] drug  (d00049)' );
ok ( grep ( { $_->{'cdrug'} eq 'd00012' }  @info ),  'get_component_info [0] returned cdrug (d00012)' );
ok ( grep ( { $_->{'cdrug'} eq 'd00049' }  @info ),  'get_component_info returned [1] cdrug (d00049)' );
ok ( grep ( { $_->{'name'} eq  'codeine' }  @info ), 'get_component_info [0] returned name (codeine)' );
ok ( grep ( { $_->{'name'} eq  'acetaminophen' }  @info ), 'get_component_info returned [1] name  (acetaminophen)' );


$info = $drug_db->get_current_meds_search( 'dd', 'Coumadin' );
is ( scalar @{$info}, 10, 'get_current_meds_search returned 10 values for (dd, Coumadin)' );
$info = $drug_db->get_current_meds_search( 'pl', 'Coumadin', $SITE );
is ( scalar @{$info}, 0, "get_current_meds_search returned 0 values for (pl, Coumadin, $SITE)" );

$info = $drug_db->get_current_meds_search( 'dd', 'Bactrim' );
is ( scalar @{$info}, 1, 'get_current_meds_search returned 1 values for (dd, Bactrim)' );
$info = $drug_db->get_current_meds_search( 'pl', 'Bactrim', $SITE );
is ( scalar @{$info}, 2, "get_current_meds_search returned 2 values for (pl, Bactrim, $SITE)" );
exit;

##          get_drc_data

@info = $drug_db->get_drug_ids_by_brand( 'Tylenol', 'Comtrex Allergy Sinus', 'x' );
is ( scalar @info, 2, 'get_drug_ids_by_brand returned 2 values for (Tylenol, Comtrex Allergy Sinus, x)' );
ok ( grep ( { $_->{'brand'} eq 'Tylenol' } @info), 'get_drug_ids_by_brand (Tylenol) returned' );
ok ( ! grep ( { $_->{'brand'} eq 'x' } @info),     'get_drug_ids_by_brand (x) not returned' );


##          get_drug_info_by_brand

##          get_drug_info_by_brand_formulation_id

##          get_drug_info_by_formulation_id

##          get_drug_info_by_med_name_id

##          get_drug_info_by_ndc

##          get_drug_info_for_alternatives


@info = $drug_db->get_drug_interactions( 'd00002', 'd00079' );
is ( scalar @info, 2, 'get_component_info returned 2 values for (d00002,d00079) - component/component' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00002' } @info), 'drug (d00002) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00002' } @info), 'drug (d00002) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00079' } @info), 'drug (d00079) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00079' } @info), 'drug (d00079) is drug_id_2 interaction' );
ok ( grep ( { $_->{'int_id'} eq '1000187' } @info), 'int_id (1000187) is interaction' );
ok ( grep ( { $_->{'severity_id'} eq '2' } @info), 'severity_id (2) is interaction' );
is ( $info[0]->{'drug_id_1'}, $info[1]->{'drug_id_2'}, 'bi-direction 1 intreaction check OK' );
is ( $info[0]->{'drug_id_2'}, $info[1]->{'drug_id_1'}, 'bi-direction 2 intreaction check OK' );

@info = $drug_db->get_drug_interactions( 'd00090', 'd00031' );
is ( scalar @info, 4, 'get_component_info returned 4 values for (d00090,d00031) - multi-component/component' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00003' } @info), 'drug (d00003) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00003' } @info), 'drug (d0003) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00031' } @info), 'drug (d00031) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00031' } @info), 'drug (d00031) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00090' } @info), 'drug (d00090) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00090' } @info), 'drug (d00090) is drug_id_2 interaction' );
ok ( grep ( { $_->{'int_id'} eq '1000259' } @info), 'int_id (1000259) is interaction' );
ok ( grep ( { $_->{'severity_id'} eq '1' } @info), 'severity_id (1) is interaction' );

@info = $drug_db->get_drug_interactions( 'd00090', 'd03983' );
is ( scalar @info, 8, 'get_component_info returned 8 values for (d00090,d03983) - multi-component/multi-component' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00003' } @info), 'drug (d00003) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00003' } @info), 'drug (d0003) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00031' } @info), 'drug (d00031) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00031' } @info), 'drug (d00031) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00090' } @info), 'drug (d00090) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00090' } @info), 'drug (d00090) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd03983' } @info), 'drug (d03983) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd03983' } @info), 'drug (d03983) is drug_id_2 interaction' );
ok ( grep ( { $_->{'int_id'} eq '1000259' } @info), 'int_id (1000259) is interaction' );
ok ( grep ( { $_->{'severity_id'} eq '1' } @info), 'severity_id (1) is interaction' );

@info = $drug_db->get_drug_interactions( 'd00090', 'd03983', 'd99999' );
is ( scalar @info, 8, 'get_component_info returned 8 values for (d00090,d03983,d01111) - multi-component/multi-component' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00003' } @info), 'drug (d00003) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00003' } @info), 'drug (d0003) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00031' } @info), 'drug (d00031) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00031' } @info), 'drug (d00031) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd00090' } @info), 'drug (d00090) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd00090' } @info), 'drug (d00090) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'd03983' } @info), 'drug (d03983) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'd03983' } @info), 'drug (d03983) is drug_id_2 interaction' );
ok ( grep ( { $_->{'int_id'} eq '1000259' } @info), 'int_id (1000259) is interaction' );
ok ( grep ( { $_->{'severity_id'} eq '1' } @info), 'severity_id (1) is interaction' );


@info = $drug_db->get_drugs_in_formulary( $SITE, '9999999' ) ;
is ( scalar @info, 0, 'get_drugs_in_formulary returned 0 values for (9999999)' );
@info = $drug_db->get_drugs_in_formulary( $SITE,'d02376' ) ;
ok ( @info > 0, 'get_drugs_in_formulary returned 0 values for (d02376)' );
my $cnt = scalar @info;
@info = $drug_db->get_drugs_in_formulary( $SITE, 'd02376', 'd00749' ) ;
ok ( @info > $cnt, 'get_drugs_in_formulary returned 0 values for (d02376,d00749)' );


##          get_drug_strength_by_ndc

##          get_formulary_ndc_matches


$info = $drug_db->get_interaction_description( 1000002 );
ok ( $info, 'get_interaction_description returned text' );


$info = $drug_db->get_known_allergies_search( 'dd', 'Bactrim' );
is ( scalar @{$info}, 1, 'get_known_allergies_search returned 1 values for (dd, Bactrim)' );
$info = $drug_db->get_known_allergies_search( 'pl', 'Bactrim', $SITE );
is ( scalar @{$info}, 1, "get_known_allergies_search returned 1 values for (pl, Bactrim, $SITE)" );


my $data = $drug_db->get_ndc_by_brand( 'Tylenol-frm' );
is( $data, undef, "get_ndc_by_brand from Formulary (Tylenol-frm) returned a ndc ($data/99999999999)" );
my $data = $drug_db->get_ndc_by_brand( 'Tylenol' );
is( $data, '00045049750', "get_ndc_by_brand 'brand_description' (Tylenol) returned a ndc ($data/50580049660)" );
 
my $data = $drug_db->get_ndc_by_formulation_id( 121212 );
is( $data, undef, "get_ndc_by_formulation_id from Formulary (121212) returned a ndc ($data/99999999999)" );
my $data = $drug_db->get_ndc_by_formulation_id( 3819 );
is( $data, '00045049750', "get_ndc_by_formulation_id from Drug DB (3819) returned a ndc ($data/00113040378)" );

my $data = $drug_db->get_ndc_by_brand_formulation_id( 'Tylenol-frm', 121212 );
is( $data, undef, "get_ndc_by_brand_formulation_id from Formulary (Tylenol-frm/121212) returned a ndc ($data/99999999999)" );
my $data = $drug_db->get_ndc_by_brand_formulation_id( 'Tylenol Caplet', 3819 );
is( $data, '50580050130', "get_ndc_by_brand_formulation_id from Drug DB (Tylenol Caplet/3819) returned a ndc ($data/50580050130)" );



@info = $drug_db->get_picklist_alg_add ( 'Tylenol' );
is ( scalar @info,              1,           'get_picklist_alg_add returned 1 values for med name (Tylenol)' );
is ( $info[0]->{'med_name'},    'Tylenol',   'get_picklist_alg_add returned med_name (Tylenol)' );
is ( $info[0]->{'med_drug_id'}, 'd00049', 'get_picklist_alg_add returned med_drug_id (d00049)' );
is ( $info[0]->{'alg_name'},    'Tylenol',   'get_picklist_alg_add returned alg_name (Tylenol)' );
is ( $info[0]->{'alg_drug_id'}, 'd00049',   'get_picklist_alg_add returned alg_drug_id (d00049)' );

@info = $drug_db->get_picklist_alg_add ( 'Bactrim' );
is ( scalar @info,              1,           'get_picklist_alg_add returned 1 values for med name (Bactrim)' );
is ( $info[0]->{'med_name'},    'Bactrim',   'get_picklist_alg_add returned med_name (Bactrim)' );
is ( $info[0]->{'med_drug_id'}, 'd00124', 'get_picklist_alg_add returned med_drug_id (d00124)' );
is ( $info[0]->{'alg_name'},    'Bactrim',   'get_picklist_alg_add returned alg_name (Bactrim)' );
is ( $info[0]->{'alg_drug_id'}, 'd00124',   'get_picklist_alg_add returned alg_drug_id (d00124)' );

@info = $drug_db->get_picklist_alg_add ( 'Comtrex Allergy Sinus' );
is ( scalar @info, 1,                                    'get_picklist_alg_add returned 1 values for med name (Comtrex Allergy Sinus)' );
is ( $info[0]->{'med_name'},    'Comtrex Allergy Sinus', 'get_picklist_alg_add common med_name (Comtrex Allergy Sinus)' );
is ( $info[0]->{'med_drug_id'}, 'd03320',                'get_picklist_alg_add common med_name (Comtrex Allergy Sinus)' );
is ( $info[0]->{'alg_name'},    'Comtrex Allergy Sinus', 'get_picklist_alg_add common med_name (Comtrex Allergy Sinus)' );
is ( $info[0]->{'alg_drug_id'}, 'd03320',                'get_picklist_alg_add common med_name (Comtrex Allergy Sinus)' );


@info = $drug_db->get_picklist_alg_class_cat ( 'Comtrex Allergy Sinus' );
is ( scalar @info, 0, 'get_picklist_alg_class_cat returned 0 values for med name (Comtrex Allergy Sinus)' );

@info = $drug_db->get_picklist_alg_class_cat ( 'Aloe Classification' );
is ( scalar @info,           1,                     'get_picklist_alg_class_cat returned 1 values for med name (Aloe Classification)' );
is ( $info[0]->{'alg_name'}, 'Aloe Classification', 'get_picklist_alg_class_cat returned alg_name (Aloe Classification)' );
is ( $info[0]->{'class'},    '218',                 'get_picklist_alg_class_cat returned class (218)' );
is ( $info[0]->{'cat'},      '0',                   'get_picklist_alg_class_cat returned cat (0)' );

@info = $drug_db->get_picklist_alg_class_cat ( 'Pyrazoles' );
is ( scalar @info,           2,           'get_picklist_alg_class_cat returned 2 values for med name (Pyrazoles)' );
is ( $info[0]->{'alg_name'}, 'Pyrazoles', 'get_picklist_alg_class_cat returned alg_name[0] (Pyrazoles)' );
is ( $info[1]->{'alg_name'}, 'pyrazoles', 'get_picklist_alg_class_cat returned alg_name[1] (pyrazoles)' );
is ( $info[0]->{'class'},    '161',       'get_picklist_alg_class_cat returned class[0] (161)' );
is ( $info[1]->{'class'},    '161',       'get_picklist_alg_class_cat returned class[1] (161)' );
is ( $info[0]->{'cat'},      '0',         'get_picklist_alg_class_cat returned cat[0] (0)' );
is ( $info[1]->{'cat'},      '221',       'get_picklist_alg_class_cat returned cat[1] (221)' );


@info = $drug_db->get_picklist_alg_components ( $SITE, 'Tylenol' );
is ( scalar @info,              2,               'get_picklist_alg_components returned 2 values for med name (Tylenol)' );
is ( $info[0]->{'source'},      'S',             'get_picklist_alg_components returned source (S)' );
is ( $info[0]->{'med_name'},    'Tylenol',       'get_picklist_alg_components returned med_name (Tylenol)' );
is ( $info[0]->{'parent_name'}, 'p',             'get_picklist_alg_components returned parent_name (p)' );
is ( $info[0]->{'alg_name'},    'Tylenol',       'get_picklist_alg_components returned alg_name (Tylenol)' );
is ( $info[0]->{'alg_drug_id'}, 'd00049',        'get_picklist_alg_components returned alg_drug_id (d00049)' );
is ( $info[0]->{'alt_name'},    'a',             'get_picklist_alg_components returned alt_name (a)' );
is ( $info[0]->{'mnemonic'},    'm',             'get_picklist_alg_components returned mnemonic (m)' );
is ( scalar @info,              2,               'get_picklist_alg_components returned 2 values for med name (Tylenol)' );
is ( $info[1]->{'source'},      '',              'get_picklist_alg_components returned source (S)' );
is ( $info[1]->{'med_name'},    '',              'get_picklist_alg_components returned med_name (Tylenol)' );
is ( $info[1]->{'parent_name'}, '',              'get_picklist_alg_components returned parent_name (p)' );
is ( $info[1]->{'alg_name'},    'acetaminophen', 'get_picklist_alg_components returned alg_name (acetaminophen)' );
is ( $info[1]->{'alg_drug_id'}, 'd00049',        'get_picklist_alg_components returned alg_drug_id (d00049)' );
is ( $info[1]->{'alt_name'},    '',              'get_picklist_alg_components returned alt_name (a)' );
is ( $info[1]->{'mnemonic'},    '',              'get_picklist_alg_components returned mnemonic (m)' );


@info = $drug_db->get_picklist_med_add ( 'Tylenol' );
is ( scalar @info,              3,             'get_picklist_med_add returned 3 values for med name (Tylenol)' );
is ( $info[0]->{'ndc'},         '00045018618', 'get_picklist_med_add returned ndc (00045018618)' );
is ( $info[0]->{'med_name'},    'Tylenol',     'get_picklist_med_add returned med_name (Tylenol)' );
is ( $info[0]->{'med_drug_id'}, 'd00049',      'get_picklist_med_add returned med_drug_id (d00049)' );
is ( $info[0]->{'strength'},    '80 mg/0.8 mL','get_picklist_med_add returned med_name (80 mg/0.8 mL)' );
is ( $info[0]->{'route'},       'oral',        'get_picklist_med_add returned med_name (oral)' );
is ( $info[0]->{'dose'},        'liquid',      'get_picklist_med_add returned med_name (liquid)' );

@info = $drug_db->get_picklist_med_add ( '50580049660' );
is ( $info[0]->{'ndc'},         '50580049660', 'get_picklist_med_add returned ndc (50580049660)' );
is ( $info[0]->{'med_name'},    'Tylenol Regular Strength','get_picklist_med_add returned med_name (Tylenol Regular Strength)' );
is ( $info[0]->{'med_drug_id'}, 'd00049',      'get_picklist_med_add returned med_drug_id (d00049)' );
is ( $info[0]->{'strength'},    '325 mg',      'get_picklist_med_add returned med_name (325 mg)' );
is ( $info[0]->{'route'},       'oral',        'get_picklist_med_add returned med_name (oral)' );
is ( $info[0]->{'dose'},        'tablet',      'get_picklist_med_add returned med_name (tablet)' );


@info = $drug_db->get_picklist_med_find ( $SITE, '99999999999' );
is ( scalar @info, 0, 'get_picklist_med_find returned 0 values for ndc (99999999999)' );

@info = $drug_db->get_picklist_med_find ( $SITE, '00004005001' );
is ( scalar @info, 1, 'get_picklist_med_find returned 1 values for ndc (00004005001)' );
is ( $info[0]->{'med_dose'},    '1',            'get_picklist_med_find returned med_dose (1)' );
is ( $info[0]->{'med_unit'},    '2',            'get_picklist_med_find returned med_unit (2)' );
is ( $info[0]->{'med_route'},   '3',            'get_picklist_med_find returned med_route (3)' );
is ( $info[0]->{'med_sched'},   '4',            'get_picklist_med_find returned med_sched (4)' );
is ( $info[0]->{'ndc'},         '00004005001',  'get_picklist_med_find returned ndc (00004005001)' );
is ( $info[0]->{'brand'},       'Bactrim oral', 'get_picklist_med_find returned brand (Bactrim oral)' );
is ( $info[0]->{'med_name'},    'Bactrim',      'get_picklist_med_find returned med_name (Bactrim)' );
is ( $info[0]->{'med_drug_id'}, 'd00049',       'get_picklist_med_find returned med_drug_id (d00049)' );
is ( $info[0]->{'site'},        $SITE,          'get_picklist_med_find returned site ('.$SITE.')' );
is ( $info[0]->{'dose'},        'tablet',       'get_picklist_med_find returned dose (tablet)' );
is ( $info[0]->{'strength'},    '400 mg-80 mg', 'get_picklist_med_find returned strength (400 mg-80 mg)' );
is ( $info[0]->{'route'},       'oral',         'get_picklist_med_find returned route (ORAL)' );
is ( $info[0]->{'alt_name'},    'alt',          'get_picklist_med_find returned alt_name (alt)' );
is ( $info[0]->{'mnemonic'},    'mnemonic',     'get_picklist_med_find returned mnemonic (mnemonic)' );

@info = $drug_db->get_picklist_med_find ( $SITE, 'Comtrex' );
is ( scalar @info, 0, 'get_picklist_med_find returned 0 values for med name (Comtrex)' );

@info = $drug_db->get_picklist_med_find ( $SITE, 'Bactrim' );
is ( scalar @info, 2, 'get_picklist_med_find returned 2 values for med name (Bactrim)' );


@info = $drug_db->get_picklist_ndc_by_ndc_match ( $SITE, '11111111111' );
is ( $info[0],    '11111111111',     'get_picklist_ndc_by_ndc_match returned ndc (11111111111) for ndc (11111111111)' );
@info = $drug_db->get_picklist_ndc_by_ndc_match ( $SITE, '00004005001' );
is ( $info[0],    '00004005001',     'get_picklist_ndc_by_ndc_match returned ndc (00004005001) for ndc (00004005001)' );
@info = $drug_db->get_picklist_ndc_by_ndc_match ( $SITE, '13310014501' );
is ( $info[0],    '00004005001',     'get_picklist_ndc_by_ndc_match returned ndc (00004005001) for ndc (13310014501)' );


##          get_routes

##          get_route_id_by_description

##          get_rx_norm_description

##          get_rxcui_by_ndc

##          get_warnings_and_effects

##          search_allergy_picklist

##          search_drug_picklist

##          search_drug_picklist_by_name

##          update_formulary_match

##          _fancy_capitals

##          _get_drug_info_where
