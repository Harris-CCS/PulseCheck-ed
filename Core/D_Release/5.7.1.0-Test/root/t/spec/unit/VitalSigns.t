#!/usr/bin/perl -w
package Testcase::VitalSigns;
use Test::Spec;

use IBEX::Vital_signs;
use IBEX::DB;


describe "VitalSigns object" => sub {

    my $site = 1;
    my $template = 0;
    my $db = IBEX::DB->allocate();
    my $org = $db->select_row("select * from org where site = ?", $site);
    my $vital_signs;


    before all => sub {
        $vital_signs = IBEX::Vital_signs->new($site, $template);
        $vital_signs->render_vs_fields();
    };


    it "should be of class IBEX::Vital_signs" => sub {
        is(ref $vital_signs, "IBEX::Vital_signs");
    };

    it "should default to site 1 if not code share site is passed" => sub {
        my $vitals = IBEX::Vital_signs->new();

        is($vitals->{'vscs'}, 1);
    };


    it "should follow numeric or alphanumeric site setting" => sub {
        my $org_opts = IBEX::OrgOptions->new( $org->{'opts'} );
        my $setting = undef;
        if ( $org_opts->get_option( IBEX::OrgOptions::VITAL_SIGNS_NUMERIC() ) eq IBEX::OrgOptions::NUMERIC_ONLY() ) {
            $setting = 1;
        }
        is($vital_signs->get_numeric_only(), $setting);
    };



    describe "has javascript validation generation and" => sub {

        my $validation_javascript;

        before all => sub {
            $vital_signs = IBEX::Vital_signs->new($site, $template);
            $vital_signs->render_vs_fields();

            $validation_javascript = $vital_signs->add_validation_javascript();
        };


        it "should set validate_vitals to true" => sub {
            like($validation_javascript, qr/window\.validate_vitals\s*=\s*true;/);
        };

        it "should set required vital attributes to an array" => sub {
            like($validation_javascript, qr/var requiredVitalAttributes\s*=\s*\[\.*\];/);
        };

        it "should set absent vitals to an array" => sub {
            like($validation_javascript, qr/var absentVitals\s*=\s*\[\.*\];/);
        };

        it "should output corrent numeric only setting" => sub {
            my $org_opts = IBEX::OrgOptions->new( $org->{'opts'} );
            if ( $org_opts->get_option( IBEX::OrgOptions::VITAL_SIGNS_NUMERIC() ) eq IBEX::OrgOptions::NUMERIC_ONLY() ) {
                like($validation_javascript, qr/window.vitalsNumericOnly\s*=\s*true;/);
            }
            else {
                like($validation_javascript, qr/window.vitalsNumericOnly\s*=\s*false;/);
            }



        }

    };


    describe "has range generation and " => sub {

        my @types =  ('BP Systolic', 'BP Diastolic', 'MAP', 'Pain', 'Respiration', 'Temperature', 'O2 Saturation', 'Weight (kg)');


        for my $type (@types) {

            it "should generate vital sign ranges for '$type'" => sub {

                my $object = IBEX::Vital_signs::generate_vs_data_range_hash({
                    'site' => $site,
                    'type' => $type    
                });
                is(ref $object, 'HASH');
                
            };
        }


    };

};



runtests unless caller;