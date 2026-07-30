#!/usr/bin/perl -w
# Test the autocomplete library to make sure it can be instantiated
#   and render the proper html
#

package Testcase::Autocomplete;
use Test::Spec;
use Test::Exception;

use IBEX::Autocomplete;


describe "Autocomplete " => sub {

    my $autocomplete;

    before each => sub {
        $autocomplete = IBEX::Autocomplete->new(
                'name'     =>  'test',
                'api_path' => '/pcng/api/test' ,
                'presentation_keys' => {'text' => 'value', 'important' => 'meta'},
      );
    };

    it "should be of class IBEX::Autocomplete" => sub {
        is(ref $autocomplete, 'IBEX::Autocomplete');
    };

    it "should be able to render" => sub {
        ok($autocomplete->can('render'));
    };

    describe "should validate input arguments and" => sub {

        it "should ask for api_path if data_location is remote" => sub {
            dies_ok(sub{
                IBEX::Autocomplete->new('name' => 'test');
            });
        };

        it "should ask for presentation_keys if data_location is remote" => sub {
            dies_ok(sub{
                IBEX::Autocomplete->new(
                    'name' => 'test',
                    'data_location' => 'remote',
                    'api_path' => '/some/api/path'
                );
            });
        };


        it "should ask for local_data if data_location is local" => sub {
            dies_ok(sub{
                IBEX::Autocomplete->new(
                    'name' => 'test',
                    'data_location' => 'local'
                );
            });
        };


        it "should ask for search_key if data_location is local" => sub {
            dies_ok(sub{
                IBEX::Autocomplete->new(
                    'name' => 'test',
                    'data_location' => 'local',
                    'local_data' => 'localJSVar',
                );
            });
        };



    };



    describe "generated html" => sub {
        my $name = "test-autocomplete";
        my $api_path = '/pcng/api/';
        my $html;
        my $autocomplete; 

        before all => sub {
            $autocomplete = IBEX::Autocomplete->new(
                'name'     =>  $name,
                'api_path' => $api_path,
                'presentation_keys' => {'text' => 'value', 'important' => 'meta'},
            );

            $html = $autocomplete->render();
        };


        it "should have the correct name" => sub {
            like($html, qr/name='$name'/);
        };

        it "should have the correct id" => sub {
            like($html, qr/id='$name'/);
        };

        it "should have the correct api_path" => sub {
            like($html, qr/"api_path":"$api_path"/);
        };

        it "should have presentation_keys" => sub {
            like($html, qr/presentation_keys/);
        };

        it "should pull in the autocomplete javascript" => sub {
            like($html, qr(lib\/autocomplete));
        }

    };



};

runtests unless caller;

1;