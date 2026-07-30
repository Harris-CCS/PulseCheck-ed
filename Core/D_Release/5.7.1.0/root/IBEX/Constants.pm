use strict;

package IBEX::Constants;

# Package: IBEX::Constants
#
# Purpose: Contains constants shared in all PulseCheck programs
#          Parent package for other constants packages
#
# Methods: setup_export
#
# Usage:   1: Keeps constants in IBEX::Constants namespace
#             use IBEX::Constants;
#
#          2: Imports constants to caller's namespace (only exports constants containing CAPS, numbers, and _)
#             use IBEX::Constants qw(:all);
#
#          3: Creates a child with the same options as above
#             use base 'IBEX::Constants';
#             use constant {
#             ...
#             };
#             BEGIN {
#                 IBEX::Constants::setup_export();
#             }

use base 'Exporter';

use constant {
  # Yes and No
  YES          => 'Yes',
  NO           => 'No',

  # Roles (drs.type)
  ROLE_ADMIN    => 'A',
  ROLE_PHYSC    => 'D',
  ROLE_NURSE    => 'N',
  ROLE_ASSOC    => 'S',

  # Generic Statuses
  STATUS_ACTIVE       => 'A',
  STATUS_DEFAULT      => 'D',
  STATUS_DO_NOT_SEND  => 'T',
  STATUS_ERROR        => 'E',
  STATUS_INACTIVE     => 'I',
  STATUS_SENT         => 'S',
  STATUS_PROCESSING   => 'P',
  STATUS_FAILED       => 'F',
  BIOMETRICS_ON => 'A',

  # EMAIL_REG_EXP:
  # /^[a-zA-Z0-9'._-]+ Email address must begin with alpha-numeric characters
  #                    (both lowercase and uppercase characters are allowed).
  #                    It may have periods,underscores, apostrophe and hyphens.
  #
  # @                  There must be a ‘@’ symbol after initial characters.
  #
  # [a-zA-Z0-9.-]+     After the ‘@’ sign there must be some alpha-numeric characters.
  #                    It can also contain period (‘.’) and an hyphens(‘-’).
  #
  # \.                 After the second group of characters there must be a period (‘.’).
  #                    This is to separate domain and sub domain names.
  #
  # [a-zA-Z]{2,}$/     Finally, the email address must end with at least two alpha characters
  #                    (both lowercase and uppercase characters are allowed).
  EMAIL_REG_EXP => '^[a-zA-Z0-9\'._-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  
  PASSWORD_MAXLENGTH => 22,
};

use constant STATUS_DISPLAY => {
  STATUS_ACTIVE()      => 'Active',
  STATUS_PROCESSING()  => 'Processing',
  STATUS_DEFAULT()     => 'Default',
  STATUS_DO_NOT_SEND() => 'Nonbillable', # active, but will not send
  STATUS_ERROR()       => 'Error',
  STATUS_INACTIVE()    => 'Inactive',
  STATUS_SENT()        => 'Sent',
  STATUS_FAILED()      => 'Failed',
};

# Method:  setup_export
# Purpose: Add constants to the EXPORT_OK list and create a tag "all" in EXPORT_TAGS
# Params:  none
# Returns: none
sub setup_export {
    my $export_ok = [];
    my $export_tags = {};
    my $caller = caller();

    no strict 'refs';
    foreach my $constant (keys %{$caller.'::'}) {
        next if $constant eq 'BEGIN' ||
                $constant eq 'ISA' ||
                $constant eq 'EXPORT_OK' ||
                $constant eq 'EXPORT_TAGS' ||
                $constant =~ /[\Wa-z]/;
        push @{$export_ok}, $constant;
        push @{$export_tags->{'all'}}, $constant;
    }

    @{$caller.'::EXPORT_OK'} = @{$export_ok};
    %{$caller.'::EXPORT_TAGS'} = %{$export_tags};
    return;
}

BEGIN {
    setup_export();
}

1;
