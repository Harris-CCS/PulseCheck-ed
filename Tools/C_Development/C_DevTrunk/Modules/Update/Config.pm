#
# Global Configuration constants for the update package creation tool
#
#
package Update::Config;
use strict;
use warnings;

use base qw( Exporter );



use constant  ADMIN_PERMISSIONS       => 'PERMISSIONS_ADMIN';
use constant  DEVELOPER_PERMISSIONS   => 'PERMISSIONS_DEVELOPER';
use constant  SUPPORT_PERMISSIONS     => 'PERMISSIONS_SUPPORT';
use constant  ANY_PERMISSIONS         => 'unrestricted';
use constant  PERFORCE_PORT           => '1666';
use constant  PERFORCE_SERVER         => 'ross-perforce'; #ROSW0VP1
use constant  CLIENT_CONSTANT         => '_Update_Package_Client';
use constant  WEBROOT                 => "E:\\www\\";
use constant  URI_ROOT                => "http://ross-perforce:8080/";
use constant  SCRIPT_ROOT             => "E:\\www\\scripts\\";
use constant  TEMPLATE_ROOT           => "E:\\www\\templates\\";
use constant  WORKSPACE_ROOT          => "E:\\updater_workspace\\";
use constant  MERGING_WORKSPACE_ROOT  => "E:\\updater_workspace\\edpctasks\\merging\\";
use constant  HALL_DEVELOPMENT_ROOM   => "51d263daa35ac5ae4960a4ed9f5c8711";


sub import {
    no strict "refs";

    ${[caller]->[0].'::'}{$_} = ${__PACKAGE__."::"}{$_}
        foreach grep { not /^(ISA|isa|BEGIN|import|Dumper)$/ } 
            keys %{__PACKAGE__."::"};
}


1;