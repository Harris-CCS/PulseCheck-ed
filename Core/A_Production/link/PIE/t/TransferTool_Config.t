#!/usr/bin/perl -w
use strict;

use Test::More tests => 63;
use Test::Exception;
use File::Temp qw/ tempfile /;

BEGIN {
	push @INC,"c:/ibex/root/";
	push @INC,"c:/ibex/link/PIE/";
}

use_ok('TransferTool::Config');

my $configuration;
lives_ok { $configuration = TransferTool::Config->new() }
'Constructor - No Arguments';
isa_ok( $configuration, 'TransferTool::Config' );
is_deeply(
  [],
  $configuration->errors(),
  'Check errors returns an empty array.'
);

# -- Check default values
lives_ok{ $configuration->_add_error( 'SOMETHING BAD' ) } 'Verify _add_error lazy instantiation';
is_deeply(
  [ 'SOMETHING BAD' ],
  $configuration->errors(),
  'Check errors returns error message.'
);

is(
  $configuration->updated(),
  TransferTool::Config::TRUE(),
  'Verifying TransferTool::Config::updated() returns TRUE when file has not been parsed.'
);
is_deeply(
  [ TransferTool::Config::ERROR_UPDATED_MISSING_FILENAME() ],
  $configuration->errors(),
  'Check error returned.'
);

dies_ok { $configuration->interface('DOES NOT EXIST') }
'Verify TransferTool::Config::interface dies when no interfaces exist';
dies_ok { $configuration->interfaces() }
'Verify TransferTool::Config::interfaces dies when no interfaces exist';

my $result = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse(); }
'Calling TransferTool::Config::parse without filename';
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ TransferTool::Config::ERROR_MISSING_FILENAME() ],
  $configuration->errors(),
  'Check error returned.'
);

my $filename = 'c:\invalidpath';
$result = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with invalid filename ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf( TransferTool::Config::ERROR_INVALID_FILE(), $filename ) ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with invalid XML ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
my @errors = @{ $configuration->errors() };
ok( $errors[0] =~ /Unable to parse configuration file. File/,
  "Check error returned" );

$filename = invalid_xml_missing_description();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML missing instance description ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance/@description'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_missing_title();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML missing instance title ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance/@title'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_missing_instance();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML missing instance ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_missing_outbound();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML missing outbound ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance/outbound'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_multiple_outbound();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML multiple outbound ($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance/outbound'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_missing_paths();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML missing paths($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance/outbound/paths'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_multiple_paths();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML multiple paths($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::ERROR_MISSING_REQUIRED_FIELD(),
      '//instance/outbound/paths'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = invalid_xml_interface_missing_product();
$result   = TransferTool::Config::SUCCESS();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with XML interface with missing product($filename)";
is(
  $result,
  TransferTool::Config::FAILURE(),
  'Verifying call resulted in TransferTool::Config::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_PRODUCT(),
      '//instance/outbound/paths/cancel_discharge/@product'
    )
  ],
  $configuration->errors(),
  'Check error returned.'
);

$filename = valid_xml();
$result   = TransferTool::Config::FAILURE();
lives_ok { $result = $configuration->parse($filename); }
"Calling TransferTool::Config::parse with valid XML ($filename)";
is(
  $result,
  TransferTool::Config::SUCCESS(),
  'Verifying call resulted in TransferTool::Config::SUCCESS()'
);

is( $configuration->filename(),
  $filename, 'Verify filename is populated correctly' );

is(
  $configuration->description(),
  'Transfers PulseCheck trigger files to ensemble for processing',
  'Verifying description was parsed correctly()'
);

is(
  $configuration->title(),
  'Transfer Tool',
  'Verifying title was parsed correctly()'
);
is_deeply(
  $configuration->raw(),
  valid_xml_raw(),
   'Verifying results from TransferTool::Config::raw()'
);

is(
  $configuration->updated(),
  TransferTool::Config::FALSE(),
  'Verifying TransferTool::Config::updated() returns FALSE'
);

touch_file($filename);
is(
  $configuration->updated(),
  TransferTool::Config::TRUE(),
  'Verifying TransferTool::Config::updated() returns TRUE when file has been updated.'
);

my $interface;
dies_ok { $interface = $configuration->interface('DOES NOT EXIST') }
'Verify interface dies when no matching interface exists';

my $interface_name = 'cancel_discharge';
lives_ok { $interface = $configuration->interface($interface_name) }
"Retrieve inteface name ($interface_name)";
isa_ok( $interface, 'TransferTool::Config::Interface' );

my @interfaces;
lives_ok { @interfaces = $configuration->interfaces() }
"Retrieve array of interfaces";
isa_ok(
  $interfaces[0],
  'TransferTool::Config::Interface',
  'Verify interfaces results contain correct object'
);
is( $interfaces[0]->name(), 'cancel_discharge', 'Checking interface name' );

unlink ($filename);
is(
  $configuration->updated(),
  TransferTool::Config::TRUE(),
  'Verifying TransferTool::Config::updated() returns TRUE whe file has been deleted.'
);
is_deeply(
  [ sprintf (TransferTool::Config::ERROR_UPDATED_INVALID_FILE(), $filename) ],
  $configuration->errors(),
  'Check error returned.'
);

lives_ok { $configuration = TransferTool::Config->new() } 'Constructor - No Arguments';
lives_ok{ $configuration->_add_interface('name', $interface) } 'Verify lazy instantiation in TransferTool::Config::_add_interface';
dies_ok{ $configuration->_add_interface() } 'Verify _add_interface dies when no name is provided';
dies_ok{ $configuration->_add_interface('name', $configuration) } 'Verify _add_interface dies when options is an invalid object';


sub invalid_xml_missing_description {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory,interval">
						<directory>
							<label>Directory</label>
							<size>40</size>
                                                        <type>path</type>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
                                                <interval>
							<label>Directory</label>
							<size>40</size>
							<val>60</val>
						</interval>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</outbound>
</instance>   
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml_missing_title {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing">
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</outbound>
</instance>  
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml_missing_instance {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<bad></bad>
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml_missing_outbound {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<inbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</inbound>
</instance>  
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml_missing_paths {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<no_paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</no_paths>
	</outbound>
</instance>  
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml_multiple_paths {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</outbound>
</instance>  
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml_multiple_outbound {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</outbound>
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</outbound>
</instance>  
XML
  close($filehandler);

  return $invalid_xml;
}

sub invalid_xml {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="QueueGeneric">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
                        <triage code="bil" description="Outbound ADT - Triage" product="PulseCheck">
				<module name="QueueGeneric">
					<active>
						<label>Outbound ADT - Triage</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</triage>
		</paths>
	</outbound>
</instance>   
XML
  close($filehandler);

  return $invalid_xml;

}

sub invalid_xml_interface_missing_product {
  my ( $filehandler, $invalid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
		</paths>
	</outbound>
</instance>   
XML
  close($filehandler);

  return $invalid_xml;

}

sub valid_xml {
  my ( $filehandler, $valid_xml ) = tempfile();

  print $filehandler <<XML;
<instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<cancel_discharge code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge>
			<cancel_discharge2 code="bil" description="Outbound ADT - Cancel Discharge" product="PulseCheck">
				<module name="TransferTool">
					<active>
						<label>Outbound ADT - Cancel Discharge</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="directory">
						<directory>
							<label>Directory</label>
							<size>40</size>
							<val>C:\\ibex\\link\\tri</val>
						</directory>
					</options>
				</module>
			</cancel_discharge2>
		</paths>
	</outbound>
</instance>   
XML
  close($filehandler);

  return $valid_xml;
}

sub valid_xml_raw {
  return {
    'instance' => {
      'outbound' => {
        'description' => 'Outbound Message',
        'paths'       => {
          'cancel_discharge' => {
            'product'     => 'PulseCheck',
            'description' => 'Outbound ADT - Cancel Discharge',
            'module'      => {
              'options' => {
                'sort'      => 'directory',
                'directory' => {
                  'val'   => 'C:\\ibex\\link\\tri',
                  'label' => 'Directory',
                  'size'  => '40'
                }
              },
              'active' => {
                'val'    => 'YES',
                'label'  => 'Outbound ADT - Cancel Discharge',
                'select' => 'YES|NO'
              },
              'name' => 'TransferTool'
            },
            'code' => 'bil'
          },
	  'cancel_discharge2' => {
            'product'     => 'PulseCheck',
            'description' => 'Outbound ADT - Cancel Discharge',
            'module'      => {
              'options' => {
                'sort'      => 'directory',
                'directory' => {
                  'val'   => 'C:\\ibex\\link\\tri',
                  'label' => 'Directory',
                  'size'  => '40'
                }
              },
              'active' => {
                'val'    => 'YES',
                'label'  => 'Outbound ADT - Cancel Discharge',
                'select' => 'YES|NO'
              },
              'name' => 'TransferTool'
            },
            'code' => 'bil'
          }
        }
      },
      'title' => 'Transfer Tool',
      'description' =>
          'Transfers PulseCheck trigger files to ensemble for processing'
    }
  };

}

sub touch_file {
  my $filename = shift;
  
  sleep 5;
  my $now = time;
  utime $now, $now, $filename;

}
