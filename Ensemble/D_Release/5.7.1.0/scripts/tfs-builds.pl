#!/usr/bin/perl

use strict;
use warnings;

use IPC::Open3; 

use lib './lib';

use MIME::Lite;
use Builder::Config;
use Intersys::PERLBIND;
use File::Temp qw/tempdir/;
use Time::localtime;
use Getopt::Long;
use Pod::Usage;
use File::Copy;

# html email background colors
use constant {
    BG_COLOR_BLANK => '#ffffff',
    BG_COLOR_ORANGE => '#ff7733', 
    BG_COLOR_PURPLE => '#4d4dff',
    BG_COLOR_DEFAULT => '#4db8ff',
    BG_COLOR_BLUE => '#4db8ff',
    BG_COLOR_DARK => '#001f33',
    FAILURE => 1,
    SUCCESS => 0,
};

my $version_name;
my $version;
my $help;
my $force;
my $no_mail;
my $patch;
my @tfs_get_flags = ( '/force', '/recursive' );
my @tfs_history_flags = ( '/noprompt', '../', '/recursive', '/v:D%s~D%s', '/format:detailed' );

&GetOptions( 'f|force'     => \$force,
             'h|help|?'    => \$help,
             'nm|nomail'   => \$no_mail,
             'p|patch=s'     => \$patch,
           );

my $current_dir = `cd`;

if( $current_dir =~m/[a-z|A-z]:\\TFS\\Ensemble\\[A-Z]_Release\\(\d\.\d\.\d\.\d)\\scripts/ ){

    $version = $1;
    $version =~s/\.//g;
}
else{
    print "Exiting, unable to determine version from directory path\n";
    exit FAILURE();
}

if( $help || ( $patch && $patch !~/[a-z]+/i ) ){

    pod2usage( -exitstatus => 0, -verbose => 1 );
}

my ( $major_version, $minor_version, $service_pack, $patch_level ) = unpack( 'A1A1A1A1', $version );

$version_name = get_version_name( "$major_version$minor_version" );

print "Version: $version_name\n";

# version specifies which namespace to load into
my $healthshare_settings = {
    'url'      => "localhost[56774]:$version_name",
    'user'     => '_SYSTEM',
    'password' => 'suspect1',
};

my $email_settings = {
    From => 'cbrowne@picis.com',
    To => 'dvose@picis.com,cbrowne@picis.com,chenson@picis.com',
    SMTP => 'mail.harriscomputer.com',
    ErrorTo   => 'dvose@picis.com,cbrowne@picis.com,chenson@picis.com', 
    NoBuildTo =>  'dvose@picis.com,cbrowne@picis.com,chenson@picis.com',
};

my $tfs_exe = '"C:\Program Files (x86)\Microsoft Visual Studio\2019\TeamExplorer\Common7\IDE\CommonExtensions\Microsoft\TeamFoundation\Team Explorer\TF.exe"';
my $release_version = join('.', $major_version,$minor_version,$service_pack,$patch_level);
my $tfs_get = "get \$/ED/Ensemble/D_Release/$release_version";
my $get_flags = join(' ', @tfs_get_flags );

my $tfs_cmd = join(' ', $tfs_exe, $tfs_get, $get_flags);

print "TFS Get Command $tfs_cmd\n";

my $tfs_get_info = `$tfs_cmd`;

print "TFS Get Command Output\n$tfs_get_info\n";

my $tfs_base_dir = 'C:\TFS\Ensemble\D_Release';
my $version_dir = "$tfs_base_dir\\$release_version\\builds\\$version_name";
my $build_dir = "$version_dir\\development";
my $builder_xml = "$version_dir\\Builder.xml";

my $config = Builder::Config->new();

my $result = $config->parse($builder_xml);

if ( $result eq Builder::Config::FAILURE ) {

    my $error = "Unable to read configuration file: $builder_xml\n";
    $error .= "The following errors have occurred:\n";
    $error .= join( "\n", @{ $config->errors() } );

    send_email(
        $email_settings->{ From },
        $email_settings->{ To },
        "ERROR: Unable to create new build from XML", $error
    );

    exit FAILURE();
}

my $latest_build = $config->build("TPV2-ED-BIDIRECT-DEV-")->get_last_build( $version_name );

if ( ! defined $latest_build ){

    my @info = ('No previous build found, creating new build');
    create_build( $config, \@info, $version_name, $version_dir, $patch );
}
else{

    # Format: YYYY-MM-DD hh:mm
    my $last_build_datetime = convert_timestamp( $latest_build->{ 'timestamp' } );

    my $current_datetime = convert_timestamp( time );

    # Zero checkins
    # No history entries were found for the item and version combination specified.

    my $history_flags = join(' ' , @tfs_history_flags);
    $history_flags = sprintf($history_flags, $last_build_datetime, $current_datetime);
    my $tfs_history = 'history';
    my $tfs_history_cmd = join(' ', $tfs_exe,$tfs_history,$history_flags);

    print "TFS HISTORY CMD: $tfs_history_cmd\n";

    my @tfs_history_info = `$tfs_history_cmd`;

    my $count = $#tfs_history_info;

    if ( $count > 0 || $force ) {

       create_build( $config, \@tfs_history_info, $version_name, $version_dir, $patch );
    }
    else {

        send_email(
          $email_settings->{ From },
          $email_settings->{ NoBuildTo },
          "No new check-ins since last build",
          "Checkin count is zero since last build created on: $last_build_datetime"
        );
    }
}

sub create_build {
    my ( $config, $checkins, $version_name, $version_dir, $patch ) = @_;

    # Connect to HealthShare/Ensemble database
    my $conn;
    my $database;
    eval {
      $conn = Intersys::PERLBIND::Connection->new( $healthshare_settings->{ url }, $healthshare_settings->{ user }, $healthshare_settings->{ password }, 0 );
      $database = Intersys::PERLBIND::Database->new($conn);
    };
  
    # If an error has occured, notify the users of the error and exit
    if ($@) {
      my $subject = sprintf("ERROR: Unable to connect to HealthShare (%s)", $healthshare_settings->{ url });
      send_error($subject, $@);
    }

    # Call PICISDEV.Utilities.CreateBuildsCaptureOutput() which is a wrapper
    # for PICIS.Installer.Builder.CreateBuilds() that captures all of the output to
    # a file.
    my $log_file = sprintf ('%s\build-log.txt', tempdir());

    my $status;
    eval {
      $status = $database->run_class_method(
        "PICISDEV.Utilities", "CreateBuildsCaptureOutput",
        $config->filename(),  $log_file
      );
    };

    my $xxx = $config->filename();

    print "LOG FILE: $log_file\n";

    print "CONFIG FILENAME: $xxx\n";

    if ($@) {
      send_error("ERROR: Unable to create build", "$status\n" . $@);
      exit FAILURE();
    }

    my $latest_build = $config->build("TPV2-ED-BIDIRECT-")->get_last_build( $version_name );

    my $subject = "BUILD AVAILABLE - $latest_build->{name}";

    my $build_path = $latest_build->{path};
    my $build_name = $latest_build->{name};

    # If patch option supplied, move the build into that directory
    if ( defined $patch ){

        $patch = uc $patch;

        my $patch_dir = "$version_dir\\Patch_$patch";

        unless( -d $patch_dir ){

            print "Creating new patch directory: $patch_dir\n";
            system "mkdir $patch_dir";
        }

        print "Moving build: $build_path into patch directory $patch_dir\n";
      	move($build_path,"$patch_dir\\$build_name");

        $build_path = "$patch_dir\\$build_name";

        update_instructions_file( $build_path );
    }

    my $body = send_html_email( $build_name, $build_path, $checkins );

    send_email(
      $email_settings->{ From },
      $email_settings->{ To },
      $subject, 
      $body,
      $log_file
    );
}

sub get_version_name {

    my $major_minor_version = shift;

    my %release_versions = (
	'56' => 'Edelweiss',
        '57' => 'Fairmont',
        '58' => 'GreatBear',
    );

    return $release_versions{ $major_minor_version };
}

sub send_email {

    my ( $from, $to, $subject, $data, $attachment ) = @_;

    if ( $no_mail ){
       return;
    }

    ### Create a new single-part message, to send a GIF file:
    my $msg = MIME::Lite->new(
        From    => $from,
        To      => $to,
        Subject => $subject,
        Data    => $data,
        Type     =>'text/html',
    );

    if ( defined $attachment ) {
      $msg->attach(
        Type        => 'TEXT',
        Path        => $attachment,
        Disposition => 'attachment'
      );
    }

    ### use Net:SMTP to do the sending
    #print $email_settings->{ SMTP };
    $msg->send('smtp',$email_settings->{ SMTP }, Debug=>1 );
}

sub send_error {
    my ($subject, $data) = @_;
   
    # Send Email
    send_email(
      $email_settings->{ From },
      $email_settings->{ ErrorTo },
      $subject, $data
    );
    
    print STDERR "#################### ERROR ####################\n";
    print STDERR "$subject\n";
    print STDERR "$data\n";
    
    exit FAILURE();
}

sub send_html_email {

    my ($build_name, $build_path, $checkins) = @_;

    my $background = BG_COLOR_DEFAULT(); 

    my $font = 'font-family: <b>Calibri, Arial, Helvetica, sans-serif; font-size: 14px;';
    my $td = 'border-width: 1px; padding: 8px; border-style: solid; border-color: #d3d3d3;';

    my $message = sprintf( '<p style="%s">Build: %s</p>', $font, $build_name );
    $message
      .= sprintf(
    '<p style="%s">Location: %s',
    $font, $build_path );

    $message
      .= '<table cellspacing="0" cellpadding="10" border="0" style="border-collapse:collapse;">';


    foreach my $line ( @{ $checkins } ) {

        # Skip lines with dashes
	if ( $line =~m/^---------/ ){
	    next;
	}

	if ( $line =~m/^Changeset:/ ){
 
            $background = BG_COLOR_DARK();
	}
	elsif ( $line =~m/^User:/ ){
	    $background = BG_COLOR_DARK();
	}
	elsif ( $line =~m/^Date:/ ){
	    $background = BG_COLOR_DARK();
	}
	elsif ( $line =~m/^Comment:|Check-in Notes:|Code Reviewer:|Performance Reviewer:|Security Reviewer:/ ){
	    $background = BG_COLOR_PURPLE();
	}
	elsif( $line =~m/^Items:/ ){

	    $background = BG_COLOR_ORANGE();
	}
	elsif( $line =~m/^\s+$/ ){
	    $background = BG_COLOR_BLANK();
	}
	else{
            $background = BG_COLOR_BLUE();
        }

	if ( $line =~m/\s(pc-\d{5})\s/i ){
	    my $ticket = $1;	
	    my $uppercase_ticket = uc($ticket);
	    $line =~s/\s$ticket\s/ <a href="https:\/\/edpulsecheck\.atlassian\.net\/browse\/$uppercase_ticket" style="color:white">$uppercase_ticket<\/a> /;
	}

        $message .= sprintf(
        '<tr><td colspan="3" valign="center" style="background: 
%s; border-width: 1px; padding: 8px; border-style: solid; border-color: #001f33; font-family: Calibri, Arial, Helvetica, sans-serif; font-size: 16px; font-weight:bold; color: #ffffff;">%s</td></tr>',
        $background,$line
      );
    }
    $message .= '</table>';

    print "$message\n";

    return $message;
}

sub convert_timestamp {

    my $epoch_timestamp = shift;

    my $datetime = localtime($epoch_timestamp);

    return sprintf(
      '%04d-%02d-%02dT%02d:%02d:%02d',
      $datetime->year + 1900,
      $datetime->mon + 1,
      $datetime->mday, 
      $datetime->hour,
      $datetime->min,
      $datetime->sec
    );
}

sub update_instructions_file {

    my $build_path = shift;

    my $instructions_file = "$build_path\\instructions.txt";

    open (FILE, '<', $instructions_file) or die "Can't open $instructions_file $!";

        chomp(my @lines = <FILE>);

    close FILE;

    my @new_instructions;

    foreach my $line ( @lines ){

        if( $line =~m/^Set vars\("SourceDirectory"\).*/ ){
            $line = "Set vars(\"SourceDirectory\") = \"$build_path\"";
        }

        push( @new_instructions, $line );
    }

    open (NEWFILE, '>', $instructions_file) or die "Can't open $instructions_file $!";

    foreach my $newline ( @new_instructions ){

        print NEWFILE "$newline\n";
    }

    close NEWFILE;  

}

=head1 NAME

	USAGE

=head1 SYNOPSIS

	Options:
		-f -force             Force build to run 
		-h -help              Option help 
		-nm -nomail           Don't send email out 
                -p -patch             Place build in patch directory ( letter A-Z )

=head1 DESCRIPTION

	Further questions => Contact Interface Team

=cut


GetOptions( 'f|force'     => \$force,
            'h|help|?'    => \$help,
            'nm|nomail'   => \$no_mail, 
            'p|patch'     => \$patch,
	  );


END {

        print "Build Script Complete\n";
}
