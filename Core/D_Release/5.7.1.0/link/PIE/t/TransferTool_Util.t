#!/usr/bin/perl
use strict;

use Test::More tests => 13;
use Test::Exception;
use File::Temp qw/ tempdir /;

use lib '..\..\..\root';
use_ok('TransferTool::Util');

my $directory = tempdir();
my $filename  = valid_module( $directory, 'ValidModule' );
my $result    = 'error';
lives_ok {
  $result = TransferTool::Util::require_module( $directory, 'ValidModule' );
}
"Calling TransferTool::Util::load_module with valid module ($filename)";
is( $result, undef, "Checking results (undef)" );
my $module;
lives_ok { $module = ValidModule->new() } 'Constructor - No Arguments';
isa_ok( $module, 'ValidModule' );

$filename = invalid_module( $directory, 'InvalidModule' );
lives_ok {
  $result = TransferTool::Util::require_module( $directory, 'InvalidModule' );
}
"Calling TransferTool::Util::load_module with invalid module ($filename)";
like(
  $result,
  qr/has the following error/,
  'Checking for ERROR_INVALID_MODULE error'
);

lives_ok {
  $result = TransferTool::Util::require_module( $directory, 'doesnotexist' );
}
"Calling TransferTool::Util::load_module invalid filename ($filename)";
is(
  $result,
  sprintf(
    TransferTool::Util::ERROR_MISSING_FILENAME(),
    'doesnotexist',
    sprintf( '%s\%s.pm', $directory, 'doesnotexist' ),
    "Checking call has errors"
  ), 'Checking for ERROR_MISSING_FILENAME error'
);


is( TransferTool::Util::is_blank(''),TransferTool::Constants::TRUE(), 'Checking for is_blank returns true when empty');
is( TransferTool::Util::is_blank(),TransferTool::Constants::TRUE(), 'Checking for is_blank returns true when not defined');
is( TransferTool::Util::is_blank('  '),TransferTool::Constants::TRUE(), 'Checking for is_blank returns true when contains whitespace');
is( TransferTool::Util::is_blank('notblank'),TransferTool::Constants::FALSE(), 'Checking for is_blank returns false when empty');

sub valid_module {
  my ( $directory, $module ) = @_;

  my $filename = sprintf( '%s\%s.pm', $directory, $module );
  open( OUT, ">", $filename ) || die "Cannot create file $filename $!";
  print OUT <<module;
package $module;
use strict;
use warnings;

sub new {
    my \$class = shift;
    my \$self = bless {}, \$class;
    return \$self;
}

1;
module
  close(OUT);

  return $filename;
}

sub valid_module_updated {
  my ( $directory, $module ) = @_;

  my $filename = sprintf( '%s\%s.pm', $directory, $module );
  open( OUT, ">", $filename ) || die "Cannot create file $filename $!";
  print OUT <<module;
package $module;
use strict;
use warnings;

sub new {
    my \$class = shift;
    my \$self = bless {}, \$class;
    return \$self;
}

sub foo {
    my \$self = shift;

    return 'bar';
}

1;
module
  close(OUT);

  return $filename;
}

sub invalid_module {
  my ( $directory, $module ) = @_;

  my $filename = sprintf( '%s\%s.pm', $directory, $module );
  open( OUT, ">", $filename ) || die "Cannot create file $filename $!";
  print OUT <<module;
package $module;
use strict;
use warnings;

sub new {
    my \$class = shift;
    my \$self = bless {}
    return \$self;
}

sub foo {
    my \$self = shift;

    return 'bar';
}
module
  close(OUT);

  return $filename;
}
