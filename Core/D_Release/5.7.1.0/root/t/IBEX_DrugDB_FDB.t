# Automated tests for the IBEX::DrugDB::Multum module
use strict;

use Test::More 'no_plan';
use TestMethods;
use Data::Dumper;

use_ok('IBEX::DrugDB');
use_ok('IBEX::Org');

my $DB = IBEX::DB->create();
my $SITE = 254;
my $IBEX = IBEX::Time::timestamp();

END {
#  $DB->execute('DELETE FROM ibex..alg_picklist WHERE site=?', $SITE ); 
#  $DB->execute('DELETE FROM ibex..med_picklist WHERE site=?', $SITE ); 
#  $DB->execute('DELETE FROM ibex..frm WHERE site=?', $SITE ); 
}

$DB->execute('DELETE FROM ibex..alg_picklist WHERE site=?', $SITE );
$DB->execute('INSERT INTO ibex..alg_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, 0, 0, 'r', 's', 'S', 'Tylenol', 'G00006808', 'Tylenol', 'T', 'p', 'i', 'L001866', 'm'); 
$DB->execute('INSERT INTO ibex..alg_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, 0, 0, 'r', 's', 'S', 'Tylenol', 'G00006808', 'Tylenol liquid', 'TL', 'p', 'i', 'L001866', 'm'); 
$DB->execute('INSERT INTO ibex..alg_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, 0, 0, 'r', 's', 'S', 'acetaminophen', '', 'acetaminophen', 'A', 'p', 'i', '001605', 'm'); 

$DB->execute('DELETE FROM ibex..med_picklist WHERE site=?', $SITE ); 
$DB->execute('INSERT INTO ibex..med_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, '1', '2', '3', '4', 'G00005086', 'Bactrim tablet', 'alt', 'Bactrim', '00004005001', 'mnemonic'); 
$DB->execute('INSERT INTO ibex..med_picklist
  VALUES (?,?,?,?,?,?,?,?,?,?,?)',
  $SITE, '5', '6', '7', '8', 'G00005086', 'Bactrim liquid', 'alt1', 'Bactrim', '00004101528', 'mnemonic1'); 

$DB->execute('DELETE FROM ibex..frm WHERE site=?', $SITE ); 
$DB->execute('INSERT INTO ibex..frm(site,ndc,brand,multum,dnum,svc,aliencode,usradd,dateadd,inpat,outpat,pyxis)
  VALUES (?,?,?,?,?,?,?,?)',
  $SITE,'99999999999', 'Tylenol-frm', 121212, 'L00000','', '',0,'','Y', 'N', 'N'); 

my $OPTS = $DB->select_row("SELECT opts FROM org WHERE site=?", $SITE)->{'opts'};
substr( $OPTS, 54, 1 ) = 'F';
set_field(
  'org',
  "site=$SITE",
  {
    'opts' => $OPTS,
    'rxexactmatch' => 'N',
    'rxinpat'   => 'N',
    'rxoutpat'  => 'N',
    'rxpyxis'   => 'N',
    'medexactmatch' => 'N',
    'medinpat'   => 'N',
    'medoutpat'  => 'N',
    'medpyxis'   => 'N',
  }
);


my $org = IBEX::Org->new(get_test_site($SITE));

my $drug_db = test_object('IBEX::DrugDB', $org);

is ( $drug_db->database_name(), 'fdb', 'Site is set to FDB' );

my ( $info, @info );



##          check_if_drug_is_obsolete


##          check_picklist_alt_name
$info = $drug_db->check_picklist_alt_name ( 'XXX' );
ok ( ! $info, 'check_picklist_alt_name returned nothing for (XXX)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol' );
is ( $info, 'TYLENOL', 'check_picklist_alt_name returned (TYLENOL)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol oral' );
is ( $info, 'Tylenol oral', 'check_picklist_alt_name returned (Tylenol oral)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol tablet' );
is ( $info, 'Tylenol tablet', 'check_picklist_alt_name returned (Tylenol tablet)' );
$info = $drug_db->check_picklist_alt_name ( 'Tylenol 325 mg tablet' );
is ( $info, 'TYLENOL 325 MG TABLET', 'check_picklist_alt_name returned (TYLENOL 325 MG TABLET)' );
$info = $drug_db->check_picklist_alt_name ( 'acetaminophen' );
is ( $info, 'acetaminophen', 'check_picklist_alt_name returned (acetaminophen)' );


$info = $drug_db->check_picklist_alg_name_id ( 'XXX', 'xxx' );
ok ( ! $info, 'check_picklist_alg_name_id returned nothing for (XXX/xxx)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Tylenol', 'xxx' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (Tylenol/xxx)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Tylenol', 'G00006808' );
is ( $info, 'Tylenol', 'check_picklist_alg_name_id returned (Tylenol/G00006808)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Tylenol', 'L001866' );
is ( $info, 'Tylenol', 'check_picklist_alg_name_id returned (Tylenol/L001866)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex', 'xxx' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (Comtrex/xxx)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex', 'G00048021' );
is ( $info, 'Comtrex', 'check_picklist_alg_name_id returned Comtrex for (Comtrex/G00048021)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex', 'L001866' );
ok ( ! $info, 'check_picklist_alg_name_id returned nothing for (Comtrex/L000386)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex tablet', 'L000386' );
is ( $info, 'Comtrex', 'check_picklist_alg_name_id returned Comtrex for (Comtrex tablet/L000386)' );
$info = $drug_db->check_picklist_alg_name_id ( 'Comtrex oral liquid', 'L035285' );
is ( $info, 'Comtrex', 'check_picklist_alg_name_id returned Comtrex for (Comtrex oral liquid/L035285)' );
$info = $drug_db->check_picklist_alg_name_id ( 'acetaminophen', 1605 );
is ( $info, 'acetaminophen', 'check_picklist_alg_name_id returned acetaminophen for (acetaminophen/1605)' );


$info = $drug_db->check_picklist_med_name_id ( 'Comtrex', 'xxx' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (Comtrex/xxx)' );
$info = $drug_db->check_picklist_med_name_id ( 'Comtrex', 'L000386' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (Comtrex/L000386)' );
$info = $drug_db->check_picklist_med_name_id ( 'acetaminophen', '1605' );
ok( ! $info,  'check_picklist_alg_name_id returned nothing for (acetaminophen/1605)' );
$info = $drug_db->check_picklist_med_name_id ( 'Comtrex', 'G00048021' );
is ( $info, 'Comtrex', 'check_picklist_alg_name_id returned (Comtrex) for (G00048021)' );


##          database_name


@info = $drug_db->get_allergies(
  [1],
  {}
);
is ( scalar @info, 308, 'get_allergies returned 308 values  for class (1) - no checklist' );
is ( $info[0]->{'class'}, 1, 'get_allergies returned class (1)' );
ok ( exists $info[0]->{'name'}, 'get_allergies name field exists' );
ok ( exists $info[0]->{'drug'}, 'get_allergies drug field exists' );

@info = $drug_db->get_allergies(
  [2],
  {}
);
is ( scalar @info, 378, 'get_allergies returned 378 values  for class (2) - no checklist' );

@info = $drug_db->get_allergies(
  [1,2],
  {}
);
is ( scalar @info, 686, 'get_allergies returned 686 values for class (1,2) - no checklist' );

@info = $drug_db->get_allergies(
  [1],
  { 2684 => {} }
);
is ( scalar @info, 1, 'get_allergies returned 1 values  for class (1) - checklist (2684) - one allergy' );
is ( $info[0]->{'class'}, 1, 'get_allergies returned class (1)' );

@info = $drug_db->get_allergies(
  [1],
  { 2684 => {},
    49 => {} }
);
is ( scalar @info, 1, 'get_allergies returned 1 values  for class (1) - checklist (2684,49) - one allergy' );
is ( $info[0]->{'class'}, 1, 'get_allergies returned class (1)' );

@info = $drug_db->get_allergies(
  [1],
  { 2684 => {},
    49 => {},
    1088 => {} }
);
is ( scalar @info,4, 'get_allergies returned 2 values  for class (1) - checklist (2684,49,1088) - two allergies' );
ok ( grep ( { $_->{'name'} eq 'penicillamine' } @info), 'name (penicillamine) is an allergy' );
ok ( grep ( { $_->{'drug'} eq '001088' } @info) ,       'drug (1088) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'R01049679' } @info) ,    'drug (R01049679) is an allergy' );
ok ( grep ( { $_->{'name'} eq 'penicillin V' } @info),  'name (Penicillin V) is an allergy' );
ok ( grep ( { $_->{'drug'} eq '002684' } @info) ,       'drug (2684) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'R23069775' } @info),     'drug (R23069775) is an allergy' );
ok ( ! grep ( { $_->{'drug'} eq 49 } @info),            'drug (49) is NOT an allergy' );

@info = $drug_db->get_allergies(
  [1,2],
  { 2684 => {},
    49 => {},
    1088 => {} }
);
is ( scalar @info, 4, 'get_allergies returned 4 values  for class (1,2) - checklist (2684,49,1088) - two allergies' );

@info = $drug_db->get_allergies(
  [1,2],
  { 2684 => {},
    49 => {},
    1088 => {},
    2155 => {} }
);
is ( scalar @info, 8, 'get_allergies returned 8 values  for class (1,2) - checklist (2684,49,1088,002155) - two allergies' );
ok ( grep ( { $_->{'name'} eq 'prednisolone' } @info), 'name (penicillamine) is an allergy' );
ok ( grep ( { $_->{'drug'} eq '002155' } @info),        'drug (1088) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'R01051450' } @info),     'drug (R01051450) is an allergy' );

@info = $drug_db->get_allergies(
  [1,2],
  { 2684 => {},
    49 => {},
    1088 => {},
    2155 => { 'R01051450' => 1 }
  }
);
is ( scalar @info, 2, 'get_allergies returned 2 values  for class (1,2) - checklist (2684,49,1088,002155) - one parent' );
ok ( grep ( { $_->{'name'} eq 'prednisolone' } @info), 'name (penicillamine) is an allergy' );
ok ( grep ( { $_->{'drug'} eq '002155' } @info),        'drug (1088) is an allergy' );
ok ( grep ( { $_->{'drug'} eq 'R01051450' } @info),     'drug (R01051450) is an allergy' );


##          get_allergy_category_name


@info = $drug_db->get_allergy_class_by_category(2);
is ( scalar @info, 1, 'get_allergy_class_by_category returned 1 value for cat (2)' );
is ( $info[0], 4, 'get_allergy_class_by_category returned a 4' );


@info = $drug_db->get_allergy_class_by_category(7);
is ( scalar @info, 2, 'get_allergy_class_by_category returned 2 values for cat (7)' );


@info = $drug_db->get_allergy_class_by_drug('R01051450');
is ( scalar @info, 1, 'get_allergy_class_by_drug returned 1 values for drug (R01051450)' );
is ( $info[0], 2, 'get_allergy_class_by_drug returned a 2' );
@info = $drug_db->get_allergy_class_by_drug('000118');
is ( scalar @info, 2, 'get_allergy_class_by_drug returned 2 values for drug (000118)' );
ok ( grep ( { $_ eq 58 } @info ), 'get_allergy_class_by_drug returned a 1' );
ok ( grep ( { $_ eq 1292 } @info ), 'get_allergy_class_by_drug returned a 1' );


@info = $drug_db->get_allergy_intolerances( 
  [ 837 ],
  []
);
is ( scalar @info, 266, 'get_allergy_intolerances returned 266 values  for cdrug (000837)' );
is ( $info[0]->{'cdrug'}, '000837', 'get_allergy_intolerances returned cdrug (000837)' );
ok ( exists $info[0]->{'name'}, 'get_allergy_intolerances name field exists' );
ok ( exists $info[0]->{'drug'}, 'get_allergy_intolerances drug field exists' );

@info = $drug_db->get_allergy_intolerances( 
  [ 837 ],
  [ 'R01089162' ]
);
is ( scalar @info, 2, 'get_allergy_intolerances returned 2 values  for drug (000837) w/ checklist' );
is ( $info[0]->{'cdrug'}, '000837', 'get_allergy_intolerances returned cdrug (000837)' );
is ( $info[0]->{'drug'}, 'R01089162', 'get_allergy_intolerances returned drug (R01089162)' );
is ( $info[0]->{'name'}, 'Vitafol Ultra', 'get_allergy_intolerances returned name (Vitafol Ultra)' );


$info = $drug_db->get_allergy_parent_info ('L004071');
is ( $info->{'drug'},        'R01052647', 'get_allergy_parent_info returned drug (R01052647)' );
is ( $info->{'med_drug_id'}, 'G00004950', 'get_allergy_parent_info returned med_drug_id (G00004950)' );
is ( $info->{'alg_drug_id'}, 'L004071',   'get_allergy_parent_info returned alg_drug_id (L004071)' );


@info = $drug_db->get_alternate_ndcs ( '00300304613' );
ok ( scalar @info > 0, 'get_alternate_ndcs returned info' );
ok ( ! grep ( { $_->{'obsolete'} eq 'Y' }  @info ), 'get_alternate_ndcs returned no obsoletes' );


##          get_basic_drug_info


##          get_basic_drug_info_by_rxcui


##          get_categories


@info = $drug_db->get_components('R01083117');
is ( scalar @info, 2, 'get_components returned 4 value for (R01083117)' );
ok ( grep ( { $_ eq '012020' }  @info ), 'get_components returned (012020)' );
ok ( grep ( { $_ eq '012022' }  @info ), 'get_components returned (012022)' );
@info = $drug_db->get_components('R01048593');
is ( scalar @info, 4, 'get_components returned 4 values for (R01048593)' );
@info = $drug_db->get_components('R01083117','R01048593');
is ( scalar @info, 6, 'get_components returned 5 values for R1083117,R1048593)' );
@info = $drug_db->get_components('G1');
is ( scalar @info, 2, 'get_components returned 1 values for (G1)' );
ok ( grep ( { $_ eq '003629' }  @info ), 'get_components returned (003629)' );
ok ( grep ( { $_ eq '004615' }  @info ), 'get_components returned (004615)' );
@info = $drug_db->get_components('G2');
is ( scalar @info, 3, 'get_components returned 3 values for (G2)' );
@info = $drug_db->get_components('L1');
is ( scalar @info, 1, 'get_components returned 1 values for (L)' );
is ( $info[0], '000590', 'get_components returned (000590)' );
@info = $drug_db->get_components('L7');
is ( scalar @info, 2, 'get_components returned 2 values for (L7)' );
@info = $drug_db->get_components('1');
is ( scalar @info, 1, 'get_components returned 1 values for (1)' );
is ( $info[0], 1, 'get_components returned (1)' );


@info = @{ $drug_db->get_component_info('R1083117') };
is ( scalar @info, 2, 'get_component_info returned 2 values for (R1083117)' );
is ( $info[0]->{'drug'},  'R01083117', 'get_component_info returned drug (R00000001)' );
is ( $info[0]->{'cdrug'}, '012020',    'get_component_info returned cdrug (012020)' );
is ( $info[0]->{'name'},  'lapatinib ditosylate', 'get_component_info returned name(lapatinib ditosylate)' );
@info = @{ $drug_db->get_component_info('R1048593') };
is ( scalar @info, 8, 'get_component_info returned 8 values for (R1048593)' );
@info = @{ $drug_db->get_component_info('R1083117','R1048593') };
is ( scalar @info, 10, 'get_component_info returned 10 values for (R1083117,R1048593)' );
@info = @{ $drug_db->get_component_info('G1') };
is ( scalar @info, 2, 'get_component_info returned 2 values for (G1)' );
is ( $info[0]->{'drug'},  'G00000001', 'get_component_info returned drug (G00000001)' );
is ( $info[0]->{'cdrug'}, '003629',    'get_component_info returned cdrug (003629)' );
is ( $info[0]->{'name'},  'sertraline HCl', 'get_component_info returned name(sertraline HCl)' );
@info = @{ $drug_db->get_component_info('G2') };
is ( scalar @info, 0, 'get_component_info returned 0 values for (G2)' );
@info = @{ $drug_db->get_component_info('L1') };
is ( scalar @info, 2, 'get_component_info returned 2 values for (L1)' );
@info = @{ $drug_db->get_component_info('L7') };
is ( scalar @info, 4, 'get_component_info returned 4 values for (L7)' );
@info = @{ $drug_db->get_component_info('00539') };
is ( scalar @info, 2, 'get_component_info returned 2 values for (00539)' );
is ( $info[0]->{'drug'},  '000539', 'get_component_info returned drug (R00000001)' );
is ( $info[0]->{'cdrug'}, '000539',    'get_component_info returned cdrug (003629)' );
is ( $info[0]->{'name'},  'atazanavir sulfate', 'get_component_info returned name(sertraline HCl)' );


$info = $drug_db->get_current_meds_search( 'dd', 'Coumadin' );
is ( scalar @{$info}, 10, 'get_current_meds_search returned 10 values for (dd, Coumadin)' );
$info = $drug_db->get_current_meds_search( 'pl', 'Coumadin', $SITE );
is ( scalar @{$info}, 0, "get_current_meds_search returned 0 values for (pl, Coumadin, $SITE)" );

$info = $drug_db->get_current_meds_search( 'dd', 'Bactrim' );
is ( scalar @{$info}, 3, 'get_current_meds_search returned 3 values for (dd, Bactrim)' );
$info = $drug_db->get_current_meds_search( 'pl', 'Bactrim', $SITE );
is ( scalar @{$info}, 2, "get_current_meds_search returned 2 values for (pl, Bactrim, $SITE)" );


##          get_drc_data


@info = $drug_db->get_drug_ids_by_brand( 'Tylenol', 'Comtrex Cold-Cough', 'x' );
is ( scalar @info, 2, 'get_drug_ids_by_brand returned 2 values for (Tylenol, Comtrex Allergy Sinus, x)' );
ok ( grep ( { $_->{'brand'} eq 'Tylenol' } @info), 'get_drug_ids_by_brand (Tylenol) returned' );
ok ( ! grep ( { $_->{'brand'} eq 'x' } @info),     'get_drug_ids_by_brand (x) not returned' );


##          get_drug_info_by_brand


##          get_drug_info_by_brand_formulation_id


##          get_drug_info_by_formulation_id


##          get_drug_info_by_med_name_id


##          get_drug_info_by_ndc


##          get_drug_info_for_alternatives


@info = $drug_db->get_drug_interactions( 'R01051388', 'R01074297', '012345' );
is ( scalar @info, 2, 'get_component_info returned 2 values for (R01051388,R01074297,012345)' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01051388' } @info), 'drug (R01051388) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'R01074297' } @info), 'drug (R01074297) is drug_id_2 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01074297' } @info), 'drug (R01074297) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_2'} eq 'R01051388' } @info), 'drug (R01051388) is drug_id_2 interaction' );
is ( $info[0]->{'drug_id_1'}, $info[1]->{'drug_id_2'}, 'bi-direction 1 intreaction check OK' );
is ( $info[0]->{'drug_id_2'}, $info[1]->{'drug_id_1'}, 'bi-direction 2 intreaction check OK' );

@info = $drug_db->get_drug_interactions(  'R01051388', 'R01051450', 'R01050442' ) ;
is ( scalar @info, 4, 'get_component_info returned 4 values for (R01051388,R01074297,012345)' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01051450' } @info), 'drug (R01051388) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01050442' } @info), 'drug (R01050442) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01051388' } @info), 'drug (R01051388) is drug_id_1 interaction' );

@info = $drug_db->get_drug_interactions( 'R01051388', 'R01051450','R02106945') ;
is ( scalar @info, 4, 'get_component_info returned 4 values for (R01051388,R01051450,R02106945)' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01051450' } @info), 'drug (R01051388) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R02106945' } @info), 'drug (R02106945) is drug_id_1 interaction' );
ok ( grep ( { $_->{'drug_id_1'} eq 'R01051388' } @info), 'drug (R01051388) is drug_id_1 interaction' );

@info = $drug_db->get_drug_interactions( 'R01084535' ) ;
is ( scalar @info, 2, 'get_component_info returned 2 values for (R01084535)' );
is ( $info[0]->{'drug_id_1'}, $info[1]->{'drug_id_1'}, 'This drug interacts with itself ????' );
ok ( grep ( { $_->{'int_id'} eq '1676' } @info),  'drug (1676) is drug_id_1 interaction' );
ok ( grep ( { $_->{'int_id'} eq '30324' } @info), 'drug (30324) is drug_id_1 interaction' );

        
@info = $drug_db->get_drugs_in_formulary( $SITE, '9999999' );
is ( scalar @info, 0, 'get_drugs_in_formulary returned 0 values for (9999999)' );
@info = $drug_db->get_drugs_in_formulary( $SITE, 'R01052647' ) ;
ok ( @info > 0, 'get_drugs_in_formulary returned 1+ values for (R01050346)' );
my $cnt = scalar @info;
@info = $drug_db->get_drugs_in_formulary( $SITE, 'R01050346,R08392215' );
ok ( @info < $cnt, 'get_drugs_in_formulary returned 0 values for (R01050346,R08392215)' );
set_field(
  'org',
  "site=$SITE",
  {
    'rxexactmatch' => 'Y',
    'medexactmatch' => 'Y',
  }
);
@info = $drug_db->get_drugs_in_formulary( $SITE, 'R01050346' );
is ( scalar @info, 0, 'get_drugs_in_formulary returned 0 values for (R01050346)' );

##          get_drug_strength_by_ndc

##          get_formulary_ndc_matches


$info = $drug_db->get_interaction_description( 1 );
ok ( $info, 'get_interaction_description returned text' );


$info = $drug_db->get_known_allergies_search( 'dd', 'Tylenol' );
is ( scalar @{$info}, 1, 'get_known_allergies_search returned 1 values for (dd, Tylenol)' );
$info = $drug_db->get_known_allergies_search( 'dd', 'Albatussin CF', $SITE );
is ( scalar @{$info}, 2, "get_known_allergies_search returned 2 values for (dd, Albatussin CF)" );

$info = $drug_db->get_known_allergies_search( 'pl', 'Tylenol', $SITE );
is ( scalar @{$info}, 2, "get_known_allergies_search returned 2 values for (pl, Tylenol, $SITE)" );


$info = $drug_db->get_ndc_by_brand( 'Tylenol-frm' );
is( $info, undef, "get_ndc_by_brand from Formulary (Tylenol-frm) returned no ndc" );
$info = $drug_db->get_ndc_by_brand( 'Tylenol' );      
is( $info, '00045045224', "get_ndc_by_brand 'med name' (Tylenol) returned a ndc (00045045224)" );
$info = $drug_db->get_ndc_by_brand( 'Tylenol Cough' );
is( $info, '00045038304', "get_ndc_by_brand 'med name' (Tylenol Cough) returned a ndc ($info/00045038304)" );
$info = $drug_db->get_ndc_by_brand( 'Tylenol Cough Oral' );
is( $info, '00045038304', "get_ndc_by_brand 'routed name' (Tylenol Cough Oral) returned a ndc ($info/00045038304)" );
$info = $drug_db->get_ndc_by_brand( 'Tylenol Cough oral liquid' );
is( $info, '00045038304', "get_ndc_by_brand 'dose-form name' (Tylenol Cough oral liquid) returned a ndc ($info/00045038304)" );
 
$info = $drug_db->get_ndc_by_formulation_id( 121212 );
is( $info, undef, "get_ndc_by_formulation_id from Formulary (121212) returned no ndc" );
$info = $drug_db->get_ndc_by_formulation_id( 4489 );
is( $info, '00045045224', "get_ndc_by_formulation_id from Drug DB (4489) returned a ndc (00045045224)" );

$info = $drug_db->get_ndc_by_brand_formulation_id( 'Tylenol-frm', 121212 );
is( $info, undef, "get_ndc_by_brand_formulation_id from Formulary (Tylenol-frm/121212) returned no ndc" );
$info = $drug_db->get_ndc_by_brand_formulation_id( 'Tylenol', 4489 );
is( $info, '00045045224', "get_ndc_by_brand_formulation_id from Drug DB (Tylenol/4489) returned a ndc ($info/00045045224)" );


@info = $drug_db->get_picklist_alg_add ( 'Bactrim' );
is ( scalar @info,              1,           'get_picklist_alg_add returned 1 values for med name (Bactrim)' );
is ( $info[0]->{'med_name'},    'Bactrim',   'get_picklist_alg_add returned med_name (Bactrim)' );
is ( $info[0]->{'med_drug_id'}, 'G00005086', 'get_picklist_alg_add returned med_drug_id (G00005086)' );
is ( $info[0]->{'alg_name'},    'Bactrim',   'get_picklist_alg_add returned alg_name (Bactrim)' );
is ( $info[0]->{'alg_drug_id'}, 'L004071',   'get_picklist_alg_add returned alg_drug_id (L004071)' );

@info = $drug_db->get_picklist_alg_add ( 'Comtrex' );
is ( scalar @info, 3,                                             'get_picklist_alg_add returned 3 values for med name (Comtrex)' );
is ( $info[0]->{'med_name'}, $info[1]->{'med_name'},              'get_picklist_alg_add common med_name (Bactrim)' );
ok ( grep ( { $_->{'alg_name'} eq 'Comtrex oral liquid' } @info), 'get_picklist_alg_add returned alg_name (Comtrex oral liquid)' );
ok ( grep ( { $_->{'alg_name'} eq 'Comtrex tablet' } @info),      'get_picklist_alg_add returned alg_name (Comtrex tablet)' );
ok ( grep ( { $_->{'alg_drug_id'} eq 'L000494' } @info),          'get_picklist_alg_add returned alg_drug_id (L000494)' );


@info = $drug_db->get_picklist_alg_class_cat ( 'Comtrex' );
is ( scalar @info, 0, 'get_picklist_alg_class_cat returned 0 values for med name (Comtrex)' );

@info = $drug_db->get_picklist_alg_class_cat ( 'Mango' );
is ( scalar @info, 1, 'get_picklist_alg_class_cat returned 1 values for alg cat name (Mango)' );
is ( $info[0]->{'alg_name'}, 'Mango', 'get_picklist_alg_class_cat returned alg_name (Mango)' );
is ( $info[0]->{'class'},    '0',   'get_picklist_alg_class_cat returned class (0)' );
is ( $info[0]->{'cat'},      '1131',  'get_picklist_alg_class_cat returned cat (2)' );

@info = $drug_db->get_picklist_alg_class_cat ( 'Tetracyclines' );
is ( scalar @info,           2,               'get_picklist_alg_class_cat returned 2 values for alg class name (Tetracyclines)' );
is ( $info[0]->{'alg_name'}, 'Tetracyclines', 'get_picklist_alg_class_cat returned alg_name[0] (Tetracyclines)' );
is ( $info[0]->{'class'},    '0',             'get_picklist_alg_class_cat returned class[0] (0)' );
is ( $info[0]->{'cat'},      '478',           'get_picklist_alg_class_cat returned cat[0] (478)' );
is ( $info[1]->{'alg_name'}, 'Tetracyclines', 'get_picklist_alg_class_cat returned alg_name[1] (Tetracyclines)' );
is ( $info[1]->{'class'},    '7',             'get_picklist_alg_class_cat returned class[1] (7)' );
is ( $info[1]->{'cat'},      '0',             'get_picklist_alg_class_cat returned cat[1] (0)' );


@info = $drug_db->get_picklist_alg_components ( $SITE, 'Tylenol' );
is ( scalar @info,              1,               'get_picklist_alg_components returned 1 values for med name (Tylenol)' );
is ( $info[0]->{'source'},      'S',             'get_picklist_alg_components returned source (S)' );
is ( $info[0]->{'med_name'},    'acetaminophen', 'get_picklist_alg_components returned med_name (Tylenol)' );
is ( $info[0]->{'parent_name'}, 'p',             'get_picklist_alg_components returned parent_name (p)' );
is ( $info[0]->{'alg_name'},    'acetaminophen', 'get_picklist_alg_components returned alg_name (acetaminophen)' );
is ( $info[0]->{'alg_drug_id'}, '001605',        'get_picklist_alg_components returned alg_drug_id (001605)' );
is ( $info[0]->{'alt_name'},    'A',             'get_picklist_alg_components returned alt_name (a)' );
is ( $info[0]->{'mnemonic'},    'm',             'get_picklist_alg_components returned mnemonic (m)' );


@info = $drug_db->get_picklist_med_add ( 'Comtrex' );
is ( scalar @info,              3,           'get_picklist_med_add returned 3 values for med name (Comtrex)' );
is ( $info[0]->{'med_name'},    'Comtrex',   'get_picklist_med_add returned med_name (Comtrex)' );
is ( $info[0]->{'med_drug_id'}, 'G00048021', 'get_picklist_med_add returned med_drug_id (G00005086)' );
ok ( grep ( { $_->{'brand'} eq 'Comtrex tablet' } @info),   'get_picklist_alg_class_cat returned brand (Comtrex tablet)' );
ok ( grep ( { $_->{'brand'} eq 'Comtrex oral liquid' } @info),   'get_picklist_alg_class_cat returned brand (Comtrex oral liquid)' );
ok ( grep ( { $_->{'brand'} eq 'Comtrex 2 mg-30 mg-500 mg tablet' } @info),   'get_picklist_alg_class_cat returned brand (Comtrex 2 mg-30 mg-500 mg tablet)' );

@info = $drug_db->get_picklist_med_add ( '19810051302' );
is ( scalar @info, 1,                                  'get_picklist_med_add returned 1 values for med ndc (19810051302)' );
is ( $info[0]->{'med_name'}, $info[0]->{'med_name'},   'get_picklist_med_add returned med_name (Comtrex)' );
is ( $info[0]->{'med_drug_id'}, 'G00048021',           'get_picklist_med_add returned med_drug_id (G00005086)' );
is ( $info[0]->{'brand'},       'Comtrex oral liquid', 'get_picklist_med_add returned brand (Comtrex oral liquid)' );
is ( $info[0]->{'dose'},        'liquid',              'get_picklist_med_add returned dose (liquid)' );
is ( $info[0]->{'route'},       'ORAL',                'get_picklist_med_add returned route (ORAL)' );


@info = $drug_db->get_picklist_med_find ( $SITE, '64248000410' );
is ( scalar @info, 0, 'get_picklist_med_find returned 0 values for ndc (64248000410)' );

@info = $drug_db->get_picklist_med_find ( $SITE, '00004005001' );
is ( scalar @info, 1, 'get_picklist_med_find returned 1 values for ndc (00004005001)' );
is ( $info[0]->{'med_dose'},    '1',              'get_picklist_med_find returned med_dose (1)' );
is ( $info[0]->{'med_unit'},    '2',              'get_picklist_med_find returned med_unit (2)' );
is ( $info[0]->{'med_route'},   '3',              'get_picklist_med_find returned med_route (3)' );
is ( $info[0]->{'med_sched'},   '4',              'get_picklist_med_find returned med_sched (4)' );
is ( $info[0]->{'ndc'},         '00004005001',    'get_picklist_med_find returned ndc (00004005001)' );
is ( $info[0]->{'brand'},       'Bactrim tablet', 'get_picklist_med_find returned brand (Bactrim oral)' );
is ( $info[0]->{'med_name'},    'Bactrim',        'get_picklist_med_find returned med_name (Bactrim)' );
is ( $info[0]->{'med_drug_id'}, 'G00005086',      'get_picklist_med_find returned med_drug_id (G00005086)' );
is ( $info[0]->{'site'},        '254',            'get_picklist_med_find returned site (254)' );
is ( $info[0]->{'dose'},        'tablet',         'get_picklist_med_find returned dose (tablet)' );
is ( $info[0]->{'strength'},    '400 mg-80 mg',   'get_picklist_med_find returned strength (400 mg-80 mg)' );
is ( $info[0]->{'route'},       'ORAL',           'get_picklist_med_find returned route (ORAL)' );
is ( $info[0]->{'alt_name'},    'alt',            'get_picklist_med_find returned alt_name (alt)' );
is ( $info[0]->{'mnemonic'},    'mnemonic',       'get_picklist_med_find returned mnemonic (mnemonic)' );

@info = $drug_db->get_picklist_med_find ( $SITE, 'Comtrex' );
is ( scalar @info, 0, 'get_picklist_med_find returned 0 values for med name (Comtrex)' );

@info = $drug_db->get_picklist_med_find ( $SITE, 'Bactrim' );
is ( scalar @info, 2, 'get_picklist_med_find returned 2 values for med name (Bactrim)' );


@info = $drug_db->get_picklist_ndc_by_ndc_match ( $SITE, '11111111111' );
is ( scalar @info, 1, 'get_picklist_ndc_by_ndc_match returned 1 values for ndc (11111111111)' );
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
