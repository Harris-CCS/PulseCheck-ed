################################################################################
#
# Name: Ezternal_Links.pm
#
# Description: This library is used to add/change/delete external links
#              information in the database. It is also used to retrieve
#              external link information from the database.
#
################################################################################
package IBEX::External_Links;

use strict;

use IBEX::die_handler;
use IBEX::AUTH;
use IBEX::DB;
use IBEX::Time;
use IBEX::Utils;

sub new {
  my ( $class, $site ) = @_;

  my $obj_ref = _get_external_links( $site );

  bless $obj_ref, $class;
  return $obj_ref;
}

################################################################################
#
# Name: add_external_link
#
# Description: Adds a new external link to the table.
#
# Input: A hash containing link, description, user, site and id as keys
#
################################################################################
sub add_external_link {
  my $self     = shift;
  my %new_link = @_;

  # build url - add JavaScript if url is to open in new wimdow
  my $link;
  $new_link{ 'link' } =~ tr/'"//d;

  if ( $new_link{ 'new_window' } ) {
    my $name = $new_link{ 'description' };
    $name =~ s/\W//g
      ;   ##Non-word characters in the window name will break JavaScript
    $link =
        "javascript:void(window.open('"
      . $new_link{ 'link' } . "','"
      . $name . "'));";
  }
  else {
    $link = $new_link{ 'link' };
  }

  $new_link{ 'description' } =~ s/^\s+|\s+$//g;
  my $time = IBEX::Time::timestamp_no_seconds();
  my $db   = IBEX::DB->create();
  my $sql =
    "INSERT INTO external_links (site, description, link, add_user, add_date)
             VALUES (?,?,?,?,?)";

  $db->execute( $sql,
                $new_link{ 'site' },
                $new_link{ 'description' },
                $link, $new_link{ 'user' }, $time );
  my $data_error = $db->error();
  $db->close();

  if ( $data_error ) {
    IBEX::Utils::dtfl( $sql, $data_error, '', $IBEX::AUTH::USER_SITE );
    IBEX::Utils::wlr( 'F' );
  }
}

################################################################################
#
# Name: modify_external_link
#
# Description: Modifies an existing external link to the table.
#
# Input: A hash containing link, description, user, site and id as keys
#
################################################################################
sub modify_external_link {
  my $self        = shift;
  my %modify_link = @_;

  # build url - add JavaScript if url is to open in new wimdow
  my $link;
  $modify_link{ 'link' } =~ tr/'"//d;

  if ( $modify_link{ 'new_window' } ) {
    my $name = $modify_link{ 'description' };
    $name =~ s/\W//g
      ;   ##Non-word characters in the window name will break JavaScript
    $link =
        "javascript:void(window.open('"
      . $modify_link{ 'link' } . "','"
      . $name . "'));";
  }
  else {
    $link = $modify_link{ 'link' };
  }

  $modify_link{ 'description' } =~ s/^\s+|\s+$//g;
  my $time = IBEX::Time::timestamp_no_seconds();
  my $db   = IBEX::DB->create();
  my $sql  = "UPDATE external_links SET description = ?,
             link = ?, change_user = ?, change_date = ?
             WHERE id = ? and site = ?";

  $db->execute(
                $sql,
                $modify_link{ 'description' },
                $link,
                $modify_link{ 'user' },
                $time,
                $modify_link{ 'id' },
                $modify_link{ 'site' }
              );
  my $data_error = $db->error();
  $db->close();

  if ( $data_error ) {
    IBEX::Utils::dtfl( $sql, $data_error, '', $IBEX::AUTH::USER_SITE );
    IBEX::Utils::wlr( 'F' );
  }
}

################################################################################
#
# Name: delete_external_link
#
# Description: Deletes an existing external link from the table.
#
# Input: A hash containing site and id as keys
#
################################################################################
sub delete_external_link {
  my $self        = shift;
  my %delete_link = @_;

  my $db  = IBEX::DB->create();
  my $sql = "DELETE external_links WHERE id = ? and site = ?";

  $db->execute( $sql, $delete_link{ 'id' }, $delete_link{ 'site' } );
  my $data_error = $db->error();
  $db->close();

  if ( $data_error ) {
    IBEX::Utils::dtfl( $sql, $data_error, '', $IBEX::AUTH::USER_SITE );
    IBEX::Utils::wlr( 'F' );
  }
}

################################################################################
#
# Name: _get_external_link
#
# Description: Retreives all the external links from the table for a site.
#
# Return: Returns a hash reference containing all the external links using
#         the id as the key.
#
# Input: site
#
################################################################################
sub _get_external_links {
  my $site = shift;
  my %ext_links;

  my $db = IBEX::DB->create();
  my $sql =
    "SELECT id, site, description, link FROM external_links WHERE site = $site";

  while ( my $ref = $db->select_rows( $sql ) ) {
    $ext_links{ $ref->{ 'id' } } = {
                                 site        => $ref->{ 'site' },
                                 description => $ref->{ 'description' },
                                 link        => $ref->{ 'link' }
    };
  }

  my $data_error = $db->error();
  $db->close();

  if ( $data_error ) {
    IBEX::Utils::dtfl( $sql, $data_error, '', $IBEX::AUTH::USER_SITE );
    IBEX::Utils::wlr( 'F' );
  }

  return \%ext_links;
}

1;
