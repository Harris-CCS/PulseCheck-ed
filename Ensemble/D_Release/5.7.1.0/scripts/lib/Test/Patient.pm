use strict;

## Package: Test::Patient
##
## Purpose: Module to create test patient
##
## Methods: new
##          _add_error
##          _add_interface
##          _parse_instance_info
##          _parse_interfaces
##          _reset
##          _reset_errors
##          description
##          errors
##          filename
##          interface
##          interfaces
##          parse
##          raw
##          title
##          updated
package Test::Patient;

use POSIX qw(strftime);
use File::Basename qw(dirname);

use constant {
  MALE   => 'M',
  FEMALE => 'F',
};

use constant POPULATE_FIELDS_ORDER => [ 'sex', 'first_name', 'last_name', 'personid', 'mrn', 'account_number', 'dob'];

use constant DATA_FILES => {
  'data_first_name_' . MALE()   => 'first_names_male.txt',
  'data_first_name_' . FEMALE() => 'first_names_female.txt',
  'data_last_name'              => 'last_names.txt',
};

use constant GENDER => [ 'M', 'F' ];

sub new {
  my $class = shift;
  my $self = bless {}, $class;
  return $self;
}

sub first_name {
  my ( $self, $first_name ) = @_;

  $self->{ first_name } = $first_name if defined $first_name;

  return $self->{ first_name };
}

sub last_name {
  my ( $self, $last_name ) = @_;

  $self->{ last_name } = $last_name if defined $last_name;

  return $self->{ last_name };
}

sub sex {
  my ( $self, $sex ) = @_;

  $self->{ sex } = $sex if defined $sex;

  return $self->{ sex };
}

sub mrn {
  my ( $self, $mrn ) = @_;

  $self->{ mrn } = $mrn if defined $mrn;

  return $self->{ mrn };  
}

sub account_number {
    my ( $self, $account_number ) = @_;

  $self->{ account_number } = $account_number if defined $account_number;

  return $self->{ account_number };  
}

sub personid {
    my ( $self, $personid ) = @_;

  $self->{ personid } = $personid if defined $personid;

  return $self->{ personid }; 
    
}

sub dob {
    my ( $self, $dob ) = @_;

  $self->{ dob } = $dob if defined $dob;

  return $self->{ dob }; 
    
}

sub populate {
  my ($self) = @_;

  $self->_load_test_data();
  
  $self->{ id } = strftime '%y%m%d', localtime;
  $self->{ id } .= sprintf '%04d', $self->_random_number( 1, 9999 );

  foreach my $field ( @{ POPULATE_FIELDS_ORDER() } ) {
    my $populate_method = sprintf( "_populate_%s", $field );
    $self->$field( $self->$populate_method() );
  }

}

sub _random_number {
  my ( $self, $minimum, $maximum ) = @_;

  my $range = $maximum - $minimum;
  return int( rand($range) ) + $minimum;
}

sub _populate_sex {
  my $self = shift;
  return GENDER()->[ $self->_random_number( 0, scalar( @{ GENDER() } ) ) - 1 ];
}

sub _populate_first_name {
  my $self = shift;

  my $key = 'data_first_name_' . $self->sex();
  return $self->{ $key }
      ->[ $self->_random_number( 0, scalar( @{ $self->{ $key } } ) ) - 1 ];

}

sub _populate_last_name {
  my $self = shift;

  return $self->{ data_last_name }
      ->[ $self->_random_number( 0, scalar( @{ $self->{ data_last_name } } ) - 1 )
      ];
}

sub _load_test_data {
  my ( $self, $directory ) = @_;

  # get directory from wherever Test::Patient is installed
  if ( !$directory ) {
    $directory = $INC{ 'Test/Patient.pm' };
    $directory = dirname($directory);
  }

  foreach my $field ( keys %{ DATA_FILES() } ) {
    my $data_file =
        sprintf( '%s\%s', $directory, DATA_FILES()->{ $field } );

    my $fh;
    open( $fh, $data_file )
        || die "Unable to opend data file( $data_file ): $!";

    $self->{ $field } = [];
    while (<$fh>) {
      if (/^(\S+)/) {
        push @{ $self->{ $field } }, $1;
      }
    }
    close($fh);
  }

}

sub _populate_mrn {
  my ( $self ) = @_;

  return sprintf('MRN%d', $self->{ id });  
}

sub _populate_dob {
  my ( $self ) = @_;

  return sprintf '%04d-%02d-%02d',
      $self->_random_number( 1920, 2011 ), $self->_random_number( 1, 12 ),
      $self->_random_number( 1, 28 ); 
}

sub _populate_account_number  {
  my ( $self ) = @_;

  return sprintf('ACCT%d', $self->{ id });  
}

sub _populate_personid {
  my ( $self ) = @_;

  return sprintf('PID%d', $self->{ id });  
}

1;
