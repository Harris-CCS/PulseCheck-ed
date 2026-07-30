#!/usr/bin/perl
use strict;
use warnings;

#use Win32::File qw( SetAttributes GetAttributes );
#use Win32API::File qw( :Func );
use RTF::Lexer qw( :all );

my $vendordir = 'DC123-Content8-RTF/English';
opendir my $dir, $vendordir or die "Cannot open directory '$vendordir': $!";
my @all_rtf_files = grep !/se\.rtf/i, grep /rtf$/i, readdir $dir;

for my $filename (@all_rtf_files) {
  (my $ofilename = lc $filename) =~ s/rtf$/txt/;
  next if -e $ofilename;
  
  open my $fh,  '<:encoding(UTF-8)', "$vendordir/$filename"  or die "[1] Cannot open '$filename': $!";
  open my $ofh, '>:encoding(UTF-8)', "$vendordir/$ofilename" or die "[2] Cannot open '$ofilename': $!";
  
  {
    my $p = RTF::Lexer->new( 'in' => $fh );
    
    my $token = '';
    my $header_skipped = 0;
    my $bullet = 0;
    do {
      TOKEN:
      {
        $token = $p->get_token();
        # Token is a control word
        if ($token->[0] == CWORD) {
          # If the control word is 'plain', we are done with header info
          if ($token->[1] eq 'plain') {
            $header_skipped = 1;
            next TOKEN;
          } elsif ($token->[1] eq 'pnlvlblt') {
            $bullet = 1;
            next TOKEN;
          }
          
          # Control word is 'par' => end of paragraph
          print $ofh "\n" if $token->[1] eq 'par';
        } elsif ($header_skipped) {
          if ($token->[0] == PTEXT) {
            # Token is text - just print it
            print $ofh $token->[1];
          } elsif ($token->[0] == ENHEX) {
            # Handle hexadecimal codes
            if ($token->[1] eq '92') {
              # 0x92 is a single quote
              print $ofh "'";
            } elsif ($token->[1] eq '93' or $token->[1] eq '94') {
              # 0x93 and 0x94 are double quotes
              print $ofh '"';
            } elsif ($token->[1] eq 'b7') {
              # 0xb7 is a bullet point - print a dash only if we are in a bullet point token
              next TOKEN unless $bullet;
              print $ofh '- ';
              $bullet = 0;
            } elsif ($token->[1] eq 'ba') {
              print $ofh chr hex 'b0';
            } else {
              # Otherwise print the hexadecimal character as is.  This will handle all
              # Spanish diacritical characters
              print $ofh chr hex $token->[1];
            }
          }
        }
      }
    } until $p->is_stop_token( $token );
    $p = undef;
  }
  
  close $fh  or warn "[3] Cannot close $filename: $!";
  close $ofh or warn "[4] Cannot close $ofilename: $!";
}
