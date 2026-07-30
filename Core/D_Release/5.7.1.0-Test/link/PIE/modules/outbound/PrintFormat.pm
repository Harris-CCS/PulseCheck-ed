package PrintFormat;

use strict;
use CGI;
use HIE;
use Config;
use corelib;
use TPED::DB;
use TPED::Parse;
use File::Copy;
use File::Path;
use IOS::Adapter;
use TPED::Patient;
use IOS::Patient;
use IOS::Document;
use MIME::Base64;
use base 'corelib';
use outbound::DBUpdates;
use Scalar::Util qw(blessed);
use TPED::ProblemListFactory;
use IBEX::EMR;

use constant {
  'SB'  => chr(11),
  'EB'  => chr(28),
  'CR'  => chr(13), 
  'FF'  => chr(12),
  'ESC' => chr(27),
  'PNR' => 'urn:ihe:iti:2007:ProvideAndRegisterDocumentSet-b',
  'HTTP_OK' => 200,
};

sub new {
  my $class = shift;
  my $heap  = shift;
  my $path  = $heap->{paths};
  my $self  = {};
  bless( $self, $class );

  unless($heap->{'code'} =~ /hie/i) {
    eval{
      require "$path->{ 'local_root' }root\\lib31.ibx";
      require "$path->{ 'outbound'}\\BillStatus.pm";
    };

    if ($@) {
      print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::new() Error require failed for liblynx.pm $@\r\n";
      $self = undef;
    }
  }

  $self->{db}      = (defined $heap->{dbh} ? $heap->{'dbh'} : TPED::DB->new());  
  $self->{data}    = $heap->{data};  
  $self->{trace}   = $heap->{msgtrace};  
  $self->{options} = $heap->{options};

  return $self;
}

sub process_chart {
  my $self = shift;
  my $heap = shift;

  $self->{'root'} = $heap->{'paths'}->{'root'};

  my $patdata   = $self->{'data'}->{'fields'}->{'patient'};
  my $queuefile = $heap->{queuelist}->{queue}.$IBEX::DIR.$patdata->{'ibex'}; ## ibex file \bil \chg \txt

  my $prtfile    = $heap->{'data'}->{'temp'}->{'prtfile'};
  my $nct_chart  = IBEX::EMR->new($patdata->{'site'}, $patdata->{'ibex'});
  my $sendresult = 'N';

  if ( $nct_chart ) {
    my $outfile = $self->{'data'}->{'temp'}->{'patientfileformat1'}.'_PTCHART';
    if ($self->{'options'}->{'outfmt'}->{'val'} eq 'postscript' && $self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET'){     
      return $self->_check_copy($outfile,$prtfile,'PS',$sendresult);
    }

    ## chart pdf file
    ##
    if ($self->{'options'}->{'outfmt'}->{'val'} eq 'pdf' && 
        $self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET') {
      my $retval;
      my $gswin32_ctr = 0;
      my $lib03_gs_format = ' -dNOPAUSE -dBATCH -q -sDEVICE=pdfwrite -sOutputFile=';
      my $prog    = 'gswin32c';
      my $pdffile = $heap->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$outfile.'.PDF';
      $prog = $self->{'root'} . 'utils'.$IBEX::DIR.'gs'.$IBEX::DIR.'bin'.$IBEX::DIR.$prog . $lib03_gs_format . $pdffile .' '.$prtfile;
      while(! open(FH,"$prog |") && $gswin32_ctr < 5) {
        $gswin32_ctr++;
        if ($gswin32_ctr == 5) {
          print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::process_chart() Error - failed to open gswin32c for PDF\r\n$prog $!\r\n";
          return;
        }
      }
      while(<FH>) {
        $retval .= $_;
      }
      close FH;

      if ($self->{trace}->{trace_on}) {
        $self->{trace}->{add}->("pdf prog: $prog   RETVAL:$retval");
      }

      if ($retval != 0) {
        $self->{logger}->add_info($self->{message_id},'PE_47',"$retval: $prog");            
        corelib::remove_file($queuefile);
        
        if (exists $heap->{'options'}->{'lynx'}) {
          my $billtocode = $self->{'siteconf'}->{'gotecode'};
          if ($self->{'siteconf'}->{'gotecode'} ne 'N' &&      
              $self->{'options'}->{unqueuetype}->{'val'} eq 'chart') {
            BillStatus->new($heap)->update_billstatus($heap,'OTH',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});  
          }
        }
        return;
      }

      corelib::remove_file($prtfile);
      return $self->_check_copy($outfile,$pdffile,'PDF',$sendresult);
    }

    ## chart tif file
    ##
    if ($self->{'options'}->{'outfmt'}->{'val'} eq 'tiff' && 
        $self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET') {
      my $retval;
      my $gswin32_ctr = 0;
      my $lib03_gs_format = ' -dNOPAUSE -dBATCH -sDEVICE=tiffg4 -sOutputFile=';
      my $prog = 'gswin32c';
      my $tiffile = $heap->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$outfile.'.TIF';
      $prog = $self->{'root'} . 'utils'.$IBEX::DIR.'gs'.$IBEX::DIR.'bin'.$IBEX::DIR.$prog . $lib03_gs_format . $tiffile .' '.$prtfile;

      while(! open(FH,"$prog |") && $gswin32_ctr < 5) {
        $gswin32_ctr++;
        if ($gswin32_ctr == 5) {
          print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::process_chart() Error - failed to open gswin32c for PDF\r\n$prog $!\r\n";
          return;
        }
      }

      while(<FH>) {
        $retval .= $_;
      }  
      close FH;

      if ($self->{trace}->{trace_on}) {
        $self->{trace}->{add}->("tif prog: $prog   RETVAL:$retval");
      }

      if ($retval != 0) {
        $self->{logger}->add_info($self->{message_id},'PE_47',"$retval: $prog");            
        corelib::remove_file($queuefile);
        return;
      }

      corelib::remove_file($prtfile);
      return $self->_check_copy($outfile,$tiffile,'TIF',$sendresult);
     }    
  } else {
    print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::process_chart() Error - patient chart not found for acctnum: $patdata->{'acctnum'}\r\n";
    return 'N';
    }

  if (exists $heap->{data}->{temp}->{prtchart} && scalar(@{$heap->{data}->{temp}->{prtchart}})) {  
    my ($tmpline,$linecnt,@text,$txt);

    ## Exclude headers and Footer - opt 30
    ##     
    my $exchdropt = substr($self->{'data'}->{'prtset'}->{$patdata->{'site'}},30,1); # Exclude headers and Footer - opt 30     

    ## remove unwanted characters from chart
    ##
    if ($self->{'options'}->{'outfmt'}->{'val'} eq 'ascii') {
      $linecnt++ if ($exchdropt eq 'Y'); 
      $tmpline = $self->_set_cold_header;
      push @text, $tmpline;
    }

    foreach my $tmpline (@{$heap->{data}->{temp}->{prtchart}}){
      $tmpline =~ s/\n/~/g;
      $tmpline =~ s/${\ESC}//;
      if ($self->{'options'}->{'outfmt'}->{'val'} eq 'ascii'){
        $tmpline =~ s/\(s1B/$self->{'options'}->{'sbold'}->{'val'}/g;
        $tmpline =~ s/\(s0B/$self->{'options'}->{'ebold'}->{'val'}/g;           
      } 
      next if (substr($tmpline,0,4) eq '*p1x'); ## remove end of page PCL           
      if ($self->{'options'}->{'outfmt'}->{'val'} eq 'ascii') {
        if ($exchdropt eq 'N') { 
          if ($tmpline =~ /${\FF}/) {
            $tmpline = "%%PAGE";
          } ## page break
        } else {              
          $linecnt++;         
          if ($linecnt == 60) {  
            push @text, $tmpline;
            $linecnt = 0;
            $tmpline = "%%PAGE"; ## page break                 
          }
          }
      }
      push @text, $tmpline;       
    }

    if ($self->{'options'}->{'outfmt'}->{'val'} eq 'ascii') {      
      $tmpline = "%%END";
      push @text, $tmpline;  
    }

    ## for ascii file
    ##
    if ( $self->{'options'}->{'outfmt'}->{'val'} eq 'ascii' &&
         $self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET') {        
      my $outfile      = $self->{'data'}->{'temp'}->{'patientfileformat1'}.'_PTCHART';  
      my $ptchart_file = $self->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$outfile.'.TXT';

      unless(open( TMP, '>'.$ptchart_file )){
        $self->{logger}->add_info($self->{message_id},'PE_53');                                   
        return 'N';
      }

      for my $line (@text) {
        my @lines = split('~',$line);
        for my $line2 (@lines) {
          print TMP "$line2\n";
        }
      }
      close(TMP);

      $sendresult = $self->_check_copy($outfile,$ptchart_file,'TXT',$sendresult);

      return $sendresult;      
    }
      
    delete $heap->{data}->{temp}->{prtchart};

    for ( my $tloop = 0 ; $tloop < @text; $tloop++ ) {
      my @tmplines = split /\~/, $text[$tloop];
      foreach my $aline (@tmplines) {
        $txt .= $aline . '~';
      }
    }

    if ($txt) {
      $sendresult = $self->_process_obx($heap,$txt);
    }

    return $sendresult;
  }
}

sub set_file_format {
  my $self = shift;
  my $heap = shift;

  my $outfile = $self->{'data'}->{'temp'}->{'sitefileformat1'};

  if($self->{'options'}->{'onecodefile'}->{'val'} ne 'Y') {
    $outfile = $self->{'data'}->{'temp'}->{'patientfileformat1'};
  }

  $self->{'data'}->{'temp'}->{'outfile'} = $outfile;
  
  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("FORMAT LAYER SET FILE FORMAT: OUTFILE = $outfile");
  } 

  return;  
}

sub _check_copy {
  my $self       = shift;
  my $outfile    = shift;
  my $prtfile    = shift;
  my $type       = shift;
  my $sendresult = shift;

  ## Does file exists in sourcequeue
  ##        
  unless(-e "$self->{queuelist}->{sourcequeue}\\$outfile.$type") {
    unless(copy($prtfile,"$self->{queuelist}->{sourcequeue}\\$outfile.$type")) {
      print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::_check_copy() Error - failed to copy $prtfile to $outfile.$type $!\r\n";
    }
  }

   if ($self->{'options'}->{'copy'}->{'val'} eq 'Y') {
    my $prtfilebk =  $self->{'queuelist'}->{'backupqueue'}.$IBEX::DIR.$outfile.'.'.$type;
      unless(copy($prtfile,$prtfilebk)) {
        $self->{logger}->add_info($self->{message_id},'PE_4',"$prtfile");                                       
      }
  }

  return $sendresult;
}

sub _set_cold_header {
  my $self    = shift;
  my $patdata = $self->{'data'}->{'fields'}->{'patient'};

  ## Defaults for McKesson header
  ##
  my $facility = $self->{'options'}->{asciifacility}->{'val'};
  my $doctype  = $self->{'options'}->{asciidoctype}->{'val'};
  my $rptname  = $self->{'options'}->{asciirptname}->{'val'};
  my $account  = sprintf '%012s',$patdata->{'acctnum'}; 
  my $year  = substr($patdata->{'ibex'},0,4);
  my $mm    = substr($patdata->{'ibex'},4,2);
  my $dd    = substr($patdata->{'ibex'},6,2);
  my $hh    = substr($patdata->{'ibex'},8,2);
  my $mn    = substr($patdata->{'ibex'},10,2);
  my $headerdate = $mm.'/'.$dd.'/'.$year.'^'.$hh.':'.$mn;

  ## fixed length fields for McKesson header
  ##
  my $spaces = "";
  my $flen_facility = sprintf '%-10s',$facility;
  my $flen_doctype  = sprintf '%-10s',$doctype;
  my $flen_rptname  = sprintf '%-18s',$rptname;
  my $flen_acctnum  = sprintf '%-15s',$account;
  my $flen_doc      = sprintf '%-10s',$spaces;
  my $flen_date     = sprintf '%-16s',$headerdate;
  my $flen_resident = sprintf '%-10s',$spaces;
  my $flen_subtitle = sprintf '%-30s',$spaces;
  
  my $header = '%%START'.
    $flen_facility.
    $flen_doctype.
    $flen_rptname.
    $flen_acctnum.
    $flen_doc.
    $flen_date.
    $flen_resident.
    $flen_subtitle;

  return $header;
}

## Obx line for the text interface
##
sub _process_obx {
  my $self = shift;
  my $heap = shift;
  my $text = shift;
  my %chartaddons = defined($heap->{'data'}->{'temp'}->{'chartaddons'}) ? %{$heap->{'data'}->{'temp'}->{'chartaddons'}}: ();
  my $patdata = $self->{'data'}->{'fields'}->{'patient'};
  my @sigaud  = defined($heap->{'data'}->{'temp'}->{'sigaud'}) ? @{$heap->{'data'}->{'temp'}->{'sigaud'}} : ();
  my @parseln = defined($chartaddons{'flowsheet'}) ? @{ $chartaddons{'flowsheet'} } : ();
  my @instructions = defined($chartaddons{'instructions'}) ? @{ $chartaddons{'instructions'} }: ();
  my @forms   = defined($chartaddons{'forms'}) ? @{ $chartaddons{'forms'} } : ();
  my %images  = defined($chartaddons{'images'}) ? %{ $chartaddons{'images'} }: ();
  my @patdocs = defined($chartaddons{'patdocs'}) ? @{ $chartaddons{'patdocs'} }:();

  my (@obxlines,$obxbuf,$dscctr,$buf);
  my $sendresult = 'Y';
     
  my $outfile = $self->{'data'}->{'temp'}->{'sitefileformat1'};
   if($self->{'options'}->{'onechartfile'}->{'val'} ne 'Y'){
     $outfile = $self->{'data'}->{'temp'}->{'patientfileformat1'};
   }
  $outfile .= '_PTCHART.HL7';    
  
  $text =~ s/${\CR}//g;    
  my $headerbuf = $self->build_header($heap,'txt'); 
  my $ctrobx  = 0;

  if ($self->{'options'}->{'obx'}->{'val'} eq 'N') {
    ## start multi-obx processing
    ##
    my @obxlines  = split /\~/, $text;
    foreach my $br1 (@obxlines) {
      $br1 =~ s/\(s1B/$self->{'options'}->{'sbold'}->{'val'}/g;
      $br1 =~ s/\(s0B/$self->{'options'}->{'ebold'}->{'val'}/g;
      $ctrobx++;
      if ($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}) {
        $ctrobx = 1;
        $dscctr++;
        $obxbuf .= 'DSC|'.$dscctr .CR;
        $buf = $headerbuf.$obxbuf.CR;
        undef $obxbuf;
        $self->send_record($heap,$buf,$outfile);
        $self->_set_continue_msgid($heap,$dscctr);
        $headerbuf = $self->build_header($heap,'txt'); 
      }
      $obxbuf .=  'OBX|' . $ctrobx . '|TX|ERNOTE|1|' . $br1 . '||||||P||||||' . CR;      
    }

    ## add the flowsheet
    ##
    if (scalar(@parseln)) {
      my $flowlines = @parseln;
      $ctrobx++;
      if($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}){
        $ctrobx = 1;
        $dscctr++;
        $obxbuf .= 'DSC|'.$dscctr .CR;
        $buf = $headerbuf.$obxbuf.CR;
        undef $obxbuf;
        $self->send_record($heap,$buf,$outfile);
        $self->_set_continue_msgid($heap,$dscctr);
        $headerbuf = $self->build_header($heap,'txt'); 
      }      
      $obxbuf .= 'OBX|'.$ctrobx.'|TX|ERNOTE|1|FLOWSHEET||||||P||||||'.CR;
      foreach my $plns (@parseln) {
        $ctrobx++;
        if($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}){
          $ctrobx = 1;
          $dscctr++;
          $obxbuf .= 'DSC|'.$dscctr .CR;
          $buf = $headerbuf.$obxbuf.CR;
          undef $obxbuf;
          $self->send_record($heap,$buf,$outfile);
          $self->_set_continue_msgid($heap,$dscctr);
          $headerbuf = $self->build_header($heap,'txt'); 
        }
        $obxbuf .= 'OBX|'.$ctrobx.'|TX|ERNOTE|1|'.$plns.'||||||P||||||'.CR;
      }
    }   

    ## add instructions
    ##
    if (scalar(@instructions)) {
      my $inslines = @instructions;
      $ctrobx++;
      if($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}){
        $ctrobx = 1;
        $dscctr++;
        $obxbuf .= 'DSC|'.$dscctr .CR;
        $buf = $headerbuf.$obxbuf.CR;
        undef $obxbuf;
        $self->send_record($heap,$buf,$outfile);  
        $self->_set_continue_msgid($heap,$dscctr);
        $headerbuf = $self->build_header($heap,'txt'); 
      }      
      $obxbuf .= 'OBX|'.$ctrobx.'|TX|ERNOTE|1|INSTRUCTIONS||||||P||||||'.CR;
      foreach my $ilns (@instructions){
        $ilns =~ tr/\x0A\x0D//d;
        $ctrobx++;        
        if ($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}) {
          $ctrobx = 1;
          $dscctr++;
          $obxbuf .= 'DSC|'.$dscctr .CR;
          $buf = $headerbuf.$obxbuf.CR;
          $obxbuf = '';
          $self->send_record($heap,$buf,$outfile);
          $self->_set_continue_msgid($heap,$dscctr);
          $headerbuf = $self->build_header($heap,'txt'); 
        }
        $obxbuf .= 'OBX|'.$ctrobx.'|TX|ERNOTE|1|'.$ilns.'||||||P||||||'.CR;
      }
    }  
    ## add forms
    ##
    if (scalar(@forms)) {
      $ctrobx++;
      if($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}){
        $ctrobx = 1;
        $dscctr++;
        $obxbuf .= 'DSC|'.$dscctr .CR;
        $buf = $headerbuf.$obxbuf.CR;
        undef $obxbuf;
        $self->send_record($heap,$buf,$outfile);
              $self->_set_continue_msgid($heap,$dscctr);        
        $headerbuf = $self->build_header($heap,'txt'); 
      }      
      $obxbuf .= 'OBX|'.$ctrobx.'|TX|ERNOTE|1|FORMS||||||P||||||'.CR;
      foreach my $ilns (@forms) {
        $ilns =~ tr/\x0A\x0D//d;
        $ctrobx++;
        if ($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}) {
          $ctrobx = 1;
          $dscctr++;
          $obxbuf .= 'DSC|'.$dscctr .CR;
          $buf = $headerbuf.$obxbuf.CR;
          $obxbuf = '';
          $self->send_record($heap,$buf,$outfile);
          $self->_set_continue_msgid($heap,$dscctr);
          $headerbuf = $self->build_header($heap,'txt');
        }
        $obxbuf .= 'OBX|'.$ctrobx.'|TX|ERNOTE|1|'.$ilns.'||||||P||||||'.CR;
      }
    }        
    ## end multi-obx processing
    ##
  } else {
    ## send only one OBX
    ##
    $text =~ s/\(s1B/$self->{'options'}->{'sbold'}->{'val'}/g;
    $text =~ s/\(s0B/$self->{'options'}->{'ebold'}->{'val'}/g;
    $ctrobx++;
    if (scalar(@parseln)) {
      $text .= '~ FLOWSHEET';
      foreach my $plns(@parseln){
        $text .= '~'.$plns;
      }
    }
    if (scalar(@instructions)) {
      $text = $text.'~ INSTRUCTIONS';
      foreach my $ilns (@instructions) {
        $ilns =~ tr/\x0A\x0D//d;
        $text .= '~'.$ilns;
      }
    }
    if (scalar(@forms)) {
      $text .= '~ FORMS';
      foreach my $ilns (@forms) {
        $ilns =~ tr/\x0A\x0D//d;
        $text .= '~'.$ilns;
      }
    }

    $obxbuf .= 'OBX|' . $ctrobx . '|TX|ERNOTE|1|' . $text . '||||||P||||||'.CR;
    }

  ## add the image and path
  ##
  if ($self->{'options'}->{'imageformat'}->{'val'} eq 'Base64' && $self->{'options'}->{'sndimg'}->{'val'} eq 'Y') {
    foreach my $key (keys %images) {
      my ($ipath,$los,$page,$iname) = split(/\|/,$key,4);  
      $iname = $self->_file_val($iname);
      if (exists $self->{'data'}->{'validimg'}->{$self->{'data'}->{'imgttl'}->{$patdata->{'site'}.$iname}} || @{$self->{'data'}->{'imgs'}} < 1) {
        $ctrobx++;
        if($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}){
          $ctrobx = 1;
          $dscctr++;
          $obxbuf .= 'DSC|'.$dscctr .CR;
          $buf = $headerbuf.$obxbuf.CR;
          undef $obxbuf;
          $self->send_record($heap,$buf,$outfile);
          $self->_set_continue_msgid($heap,$dscctr);
          $headerbuf = $self->build_header($heap,'txt'); 
        }          
        $images{$key} =~ tr/\x0A\x0D//d;
        $obxbuf .= 'OBX|' . $ctrobx . '|ED|||^AP^JPEG^Base64^' . $images{$key} . '||||||||||||'.CR;
      }
    }
  }

  if ($self->{'options'}->{'docformat'}->{'val'} eq 'Base64') {
    foreach my $doc (@patdocs){
      $ctrobx++;
      if($ctrobx > $self->{'options'}->{'obxnum'}->{'val'}){
        $ctrobx = 1;
        $dscctr++;
        $obxbuf .= 'DSC|'.$dscctr .CR;
        $buf = $headerbuf.$obxbuf.CR;
        undef $obxbuf;
        $self->send_record($heap,$buf,$outfile);  
          $self->_set_continue_msgid($heap,$dscctr);        
        $headerbuf = $self->build_header($heap,'txt'); 
      }      
      $doc =~ tr/\x0A\x0D//d;
      $obxbuf .= 'OBX|'.$ctrobx.'|ED|||^AP^PDF^Base64^'.$doc .'||||||||||||' . CR;
    }
  }

  if ($self->{'options'}->{'imageformat'}->{'val'} eq 'Path' &&
      $self->{'options'}->{'sndimg'}->{'val'} eq 'Y') {
    my $ctrz01 = 0;
    foreach my $key (keys %images) {
      my ($ipath,$los,$page,$iname) = split(/\|/, $key);
      $iname = $self->_file_val($iname);
      if (exists $self->{'data'}->{'validimg'}->{$self->{'data'}->{'imgttl'}->{$patdata->{'site'}.$iname}} || @{$self->{'data'}->{'imgs'}} < 1){
        $ctrz01++;
        $obxbuf .= 'Z01|' . $ctrz01 . '|' . $ipath . '|image||||||||||||' . CR;
      }
    }
  }
   
  if ($self->{'options'}->{'docformat'}->{'val'} eq 'Base64') {
    my $ctrz02 = 0;
    foreach my $doc (@patdocs){
      $ctrz02++;
      $obxbuf .= 'Z02|'.$ctrz02.'||pat doc image||||||||||||'.CR;
    } 
  }
  
  if ($self->{'options'}->{'requireanysig'}->{'val'} eq 'Y') {  
    foreach my $docnum (@sigaud) {
      $obxbuf .= 'Z03|CHART NOT SIGNED|'.$self->{'data'}->{'doctors'}->{$docnum}->{'name'}.CR;
    }
  }

  $buf  = $headerbuf.$obxbuf;
  if ($self->{'options'}->{'sendhgtwgt'}->{'val'} eq 'Y') {  
    $buf .= $self->process_height_weight($heap,'txt');
  }
  $buf .= CR;

  $self->send_record($heap,$buf,$outfile);

  if($self->{'options'}->{'onechartfile'}->{'val'} eq 'Y'){
    $sendresult = 'P';
  }

   return $sendresult;
}

## used for continuation of messages
## Broken apart messages for same patient will
## need separate message_ids for entry into logs
##

sub _set_continue_msgid {
  my $self    = shift;
  my $heap    = shift;
  my $contid  = shift;
  my $patdata = $heap->{'data'}->{'fields'}->{'patient'};
  my $datafields = $self->{'data'}->{'fields'};
  $datafields->{'message'}->{'continuation'}  = $contid;

  my $current_msgid = $heap->{message_id};
  $self->_set_next_msgid($heap);

  $heap->{logger}->add_info($heap->{message_id},'PM_26',"Continued from message id: $current_msgid");

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("continuation $heap->{path} new message id : $heap->{message_id}");
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  return;
}

sub _set_next_msgid {
  my $self    = shift;
  my $heap    = shift;
  my $patdata = $heap->{'data'}->{'fields'}->{'patient'};
  my $datafields = $self->{'data'}->{'fields'};

  ## Update current message id
  ##
  $heap->{logger}->update_hl7($heap->{message_id}, $heap->{path},
           {'message_type'    => $datafields->{'message'}->{'type'},
            'message_event'   => $datafields->{'message'}->{'event'}}
  );

  $self->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});
  $heap->{'message_id'} = $self->{message_id};
  $heap->{'message id'} = $self->{message_id};

  ## Update current message id
  ##
  $heap->{logger}->update_hl7($heap->{message_id}, $heap->{path},
        {'site' => $patdata->{site},
        'patient_dob'     => $patdata->{dob},
        'patient_fname'   => $patdata->{fname},
        'patient_lname'   => $patdata->{lname},
        'patient_medrec'  => $patdata->{medrec},
        'patient_acctnum' => $patdata->{acctnum}},
        'message_type'    => $datafields->{'message'}->{'type'},
        'message_event'   => $datafields->{'message'}->{'event'}
  ); 

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("next msgid $heap->{path} new message id : $heap->{message_id}");
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  return;
}

## used by hl7charge.pm
##
sub process_lynxpat {
  my $self = shift;
  my $heap = shift;

  my $lynxpatctr = 0;

  if ( exists $self->{'data'}->{'fields'}->{'lynxpat'} &&
       ref $self->{'data'}->{'fields'}->{'lynxpat'} eq 'ARRAY' ) {
    $lynxpatctr  = scalar(@{$self->{'data'}->{'fields'}->{'lynxpat'}});
    $lynxpatctr -= 1 if ($lynxpatctr);
  }
  
  return ($lynxpatctr ? $self->build_hl7($heap,'Z11',$lynxpatctr) : '');
}

## gets the images information from xml Chart
## HASH $images{$ipath.'|'.$los.'|'.$page.'|'.$desc} = $encoding;
## image comes back from ibex5l encoded
##
sub process_images {
  my $self = shift;
  my $path = shift(@_)."\\\\root";

  eval {
    require "$path\\lib31.ibx";
  };

  if ($@) {
    print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::process_images() Error - module lib31 failed to load $@\r\n";
    return;
  }  

  my $images  = $self->{'data'}->{'temp'}->{'chartaddons'}->{'images'};
  my $patdata = $self->{'data'}->{'fields'}->{'patient'};

  foreach my $imgpath (keys %{$images}) {
    $imgpath =~ /^(.*scan.*?\\)/i;
    my $scandrive = $1;

    my $encoded_contents = $images->{$imgpath};
    my ($ipath,$los,$page,$iname) = split(/\|/, $imgpath);        
    my $decoded_contents = decode_base64($encoded_contents);

    $iname = $self->_file_val($iname);
    my $code = $patdata->{'site'}.lc($iname);

    if( exists $self->{'data'}->{'validimg'}->{ $self->{'data'}->{'imgttl'}->{$code} } || 
        ! scalar(@{$self->{'data'}->{'imgs'}})) {
      my (@los,@scandrive);
      my $code = $self->{'data'}->{'imgttl'}->{$code} || $iname;
      $code    =~ s/\s/_/g;
      $iname    =~ s/\s/_/g;
      ## assign a new image path
      ##
          my $imgfle   = $self->{'data'}->{'temp'}->{'patientfileformat1'};
          my $imagext1 = $self->{'options'}->{'imagextension'}->{'val'}.'.'.$self->{'options'}->{'imageformat'}->{'val'};

          $imagext1 =~ s/\$\$CODE\$\$/$code/g;
          $imagext1 =~ s/\$\$DESCRIPTION\$\$/$iname/g;
          $imagext1 =~ s/\$\$PAGE\$\$/$page/g;
          $imagext1 =~ s/\$\$LOSECS\$\$/$los/g;
          $imgfle  .= $imagext1;

          my $outimg   =  $self->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$imgfle;
          my $outimgbk =  $self->{'queuelist'}->{'backupqueue'}.$IBEX::DIR.$imgfle;
          if ($self->{'options'}->{'imageformat'}->{'val'} eq 'PDF' || 
          $self->{'options'}->{'imageformat'}->{'val'} eq 'PS') {
              ## JPG TO PS CONVERSION
        ##
              my $tempfile = $self->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$self->{'data'}->{'temp'}->{'patientfileformat1'}.'n'.$iname.'p'.$page.'l'.$los.'.jpg';

        my @los2;
            
        push(@los,$los);
        push(@scandrive,$scandrive);

        if (open(TMP, "> $tempfile")) {
                binmode TMP;
                print TMP $decoded_contents;
                close(TMP);
                my $outfile;

          if ($self->{'options'}->{'imageformat'}->{'val'} eq 'PS') {
                  $outfile = $outimg;
          } else {
            $outfile = $self->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$self->{'data'}->{'temp'}->{'patientfileformat1'}.'n'.$iname.'p'.$page.'l'.$los.'.ps';
            }

          open(LIB31OUT, "> $outfile");
          push @los2,\@los;
          IBEX::IMAGES::_print_scan($tempfile,undef,*LIB31OUT);
          close(LIB31OUT);

          if ($self->{'options'}->{'imageformat'}->{'val'} eq 'PS' && $self->{'options'}->{'copy'}->{'val'} eq 'Y'){
            my $outfilebk = $outimgbk;
            open(LIB31OUT, "> $outfilebk");
            IBEX::IMAGES::_print_scan($tempfile,undef,*LIB31OUT);
            close(LIB31OUT);
          }

          corelib::remove_file($tempfile);
          if($self->{'options'}->{'imageformat'}->{'val'} eq 'PDF') {
            my $prog1       = 'gswin32c';
            my $retval1 = 1;
            my $gswin32_ctr = 0;
            my $prog2   = $self->{'root'} . 'utils'.$IBEX::DIR.'gs'.$IBEX::DIR.'bin'.$IBEX::DIR.$prog1.$IBEX::PRINT::LIB03_GS.$outimg.' '.$outfile;
            while($retval1 && $gswin32_ctr < 5) {
              $retval1 = system($prog2);
              last if (! $retval1);
              $gswin32_ctr++;
            }
            if ($self->{trace}->{trace_on}) {
              $self->{trace}->{add}->("pdf prog2 : $prog2 RETVAL:$retval1");
              $self->{trace}->{write}->((caller(0))[1..3]);
            }
            if ($retval1 != 0) {
              $self->{logger}->add_info($self->{message_id},'PE_47',"scan $retval1: $prog2");              
            }
            if($self->{'options'}->{'copy'}->{'val'} eq 'Y') {               
              my $retval2 = 1;
              my $gswin32_ctr = 0;
              my $prog3 = $self->{'root'}. 'utils'.$IBEX::DIR.'gs'.$IBEX::DIR.'bin'.$IBEX::DIR.$prog1.$IBEX::PRINT::LIB03_GS.$outimgbk.' '.$outfile;
              while($retval2 && $gswin32_ctr < 5) {
                $retval2 = system($prog3);
                last if (! $retval2);
                $gswin32_ctr++;
              }

              if ($self->{trace}->{trace_on}) {
                $self->{trace}->{add}->("pdf prog3: $prog3 :$retval2");
                $self->{trace}->{write}->((caller(0))[1..3]);
              }
              if ($retval2 != 0) {
                $self->{logger}->add_info($self->{message_id},'PE_47',"scan $retval2: $prog3");                  
              }
            }
  
            corelib::remove_file($outfile);
          }
        } else {
          $self->{logger}->add_info($self->{message_id},'PE_13',"image");            
          }
      } else {
        ## JPG FORMAT
        ##
        if (open(IMG, "> $outimg")) {
          binmode IMG;
          print IMG $decoded_contents;
          close(IMG);
        } else {
          $self->{logger}->add_info($self->{message_id},'PE_4',"image $iname");            
          }

        if ($self->{'options'}->{'copy'}->{'val'} eq 'Y') {
          if (open(IMGBK, "> $outimgbk")) {
            binmode IMGBK;
            print IMGBK $decoded_contents;
            close(IMGBK);
          } else {
            $self->{logger}->add_info($self->{message_id},'PE_4',"backup image $iname");               
            }
        }
        }  
    } else {
      $self->{logger}->add_info($self->{message_id},'PE_62',"$iname");        
      }
  }
}

sub build_logs {
  my $self     = shift;
  my $filetype = shift;  
  my $data     = shift;
  
  $self->{'data'}->{'logdate'} = substr( corelib::subtract_minutes($self->{'data'}->{'delaymins'}[0]), 0, 8 ) || $self->{'sysdate'};

  my $logdate = $self->{'data'}->{'logdate'};
  my $logtime = $self->{'data'}->{'logtime'};  
  my $patdata = $self->{'data'}->{'fields'}->{'patient'};
  my $systime = corelib::timestamp_no_secs();

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("buildlogs logdate  = $logdate");
    $self->{trace}->{add}->("buildlogs filetype = $filetype");
    foreach my $key (keys %{$patdata}) {
      $self->{trace}->{add}->(
         "\t".'KEY: '. $key .'  VALUE: '.$patdata->{$key}
        );
    }
  }

  ## Build the file names
  ##
  my $outfile = $self->{'options'}->{'sitefile'}->{'val'};
  $outfile  =~ s/\$\$SITEID\$\$/$self->{'data'}->{'bilsites'}->{$patdata->{'site'}}/g;
  $outfile  =~ s/\$\$LOGDATE\$\$/$self->{'data'}->{'logdate'}/g;
  $outfile  =~ s/\$\$LOGTIME\$\$/$self->{'data'}->{'logtime'}/g;
  $outfile  =~ s/\$\$SYSTIME\$\$/$systime/g;
  $outfile .= $filetype;

  ## print to log file
  ##
  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("file name before file val: $self->{'queuelist'}->{'sourcequeue'}".$IBEX::DIR."$outfile");
  }    

  my $edlg1 = $self->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$self->_file_val($outfile);  

  if ($self->{trace}->{trace_on}) {
     $self->{trace}->{add}->("buildlogs defined log $patdata->{'site'}:$edlg1");
  }

  if (open( EDLOG1, ">> $edlg1" )) {
    print EDLOG1  "DOS = ".$patdata->{'ibex'}." MRN = ".$patdata->{'medrec'}." ACCTNUM = ".$patdata->{'acctnum'}." NAME = ".$patdata->{'lname'}." ".$patdata->{'fname'}." SSN = ".$patdata->{'ssn'}."\n";
    close(EDLOG1);
  } else {
    $self->{logger}->add_info($self->{message_id},'PE_11',"$! - $edlg1");
    }

  ## print to backup log file
  ##
  if ($self->{'options'}->{'copy'}->{'val'} eq 'Y') {
    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("file name before file val: $self->{'data'}->{'backupqueue'}.$IBEX::DIR.$outfile");
       }        


    my $edlgbk1 = $self->{queuelist}->{'backupqueue'}.$IBEX::DIR.$self->_file_val($outfile);

    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("buildlogs defined BKlog $patdata->{'site'}:$edlgbk1");
       }

    if (open( EDLOGBK1, ">> $edlgbk1" )) {
      print EDLOGBK1  "DOS = ".$patdata->{'ibex'}." MRN = ".$patdata->{'medrec'}." ACCTNUM = ".$patdata->{'acctnum'}." NAME = ".$patdata->{'lname'}." ".$patdata->{'fname'}." SSN = ".$patdata->{'ssn'}."\n";
      close(EDLOGBK1);
    } else {  
      $self->{logger}->add_info($self->{message_id},'PE_11',"$! - $edlgbk1");
      }
  }

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{write}->((caller(0))[1..3]);      
   }
}

sub process_sign_log {
  my $self = shift;
  my $heap = shift;

  my $buf;
  my $z03ctr = 0;

  if (defined($heap->{'data'}->{'temp'}->{'sigaud'})) {
    foreach my $docnum (@{$heap->{'data'}->{'temp'}->{'sigaud'}}) {
      $self->{'data'}->{'fields'}->{'signature'}->[$z03ctr]->{'message'} = "CHART NOT SIGNED";
      $self->{'data'}->{'fields'}->{'signature'}->[$z03ctr]->{'name'}    = $self->{'data'}->{'doctors'}->{$docnum}->{'name'};  
      $buf .= $self->build_hl7($heap,'Z03',$z03ctr);       
    }
  }

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("Build Z03 segments: $buf");
  }

  return $buf;
}

sub build_hl7 {
  my $self      = shift;
  my $heap      = shift;
  my $segtype   = shift;
  my $sourcectr = shift;
  my $cr1 = CR;
  my $buf;
  
  my $segments = $heap->{'map rules'}->{$heap->{'path'}};
  if (! $segments->{$segtype}) {
    return $buf;
  }

  my (@flds,@subflds,$ctr);
  push (@flds,$segtype);

  foreach (@{$segments->{$segtype}}) {
    my $default = $segments->{$segtype}->[$ctr]->{'default'}->{'val'};
    my $tofield = $segments->{$segtype}->[$ctr]->{'to'}->{'field'};
    if ($tofield eq 'message.fieldseparator') {
      $ctr++; 
      next;
    }
    my $fieldnum  = $segments->{$segtype}->[$ctr]->{'from'}->{'field'};
    my $component = $segments->{$segtype}->[$ctr]->{'from'}->{'component'};
    my $subcomp   = $segments->{$segtype}->[$ctr]->{'from'}->{'subcomponent'};
    my ($fldgroup,$fieldname) = split(/\./,$tofield);

    my $fldvalue;
    if ($fldgroup =~ /\@/) {
      $fldgroup =~ s/\@//;
      if (exists $self->{'data'}->{'fields'}->{$fldgroup} &&
          ref $self->{'data'}->{'fields'}->{$fldgroup} eq 'ARRAY') {
        $fldvalue = $self->{'data'}->{'fields'}->{$fldgroup}->[$sourcectr]->{$fieldname};
      }
    } else {
      $fldvalue = $self->{'data'}->{'fields'}->{$fldgroup}->{$fieldname}; 
      }

    if ($segtype eq 'MSH') {
      $fieldnum--;
    }

    if ($component) {
      $subflds[$fieldnum][$component-1] = $fldvalue || $default;
    } else {
      $flds[$fieldnum] = $fldvalue || $default;
      }

    $ctr++; 
  }

  my $subctr = 0;
  foreach (@subflds) {      
    if (ref ($subflds[$subctr]) eq "ARRAY") {  
      $flds[$subctr] = join '^',@{$subflds[$subctr]};
    }
    $subctr++;      
  }

  $buf  = join '|',@flds;
  $buf  =~ tr/\x0D\x0A//d;
  $buf .= CR;

  return $buf;
}

sub send_log {
  my $self    = shift;
  my $heap    = shift;
  my $buf     = shift; 
  my $outfile = shift;

  if ($outfile =~ /\.HL7$/ ) {
    $buf = chr(11).$buf.chr(28).chr(13);
    my $ibex = $self->{'data'}->{'fields'}->{'patient'}->{'ibex'};
    $heap->{'data'}->{'files'}->{$outfile}->{$ibex}->{'message_id'}->{$heap->{'message_id'}} = '';
  } else {
    $buf .= "\r\n";  
    }

  my $sourcequeue = $heap->{queuelist}->{sourcequeue};
  my $backupqueue = $heap->{queuelist}->{backupqueue};

  $self->print_to_directory($heap,$sourcequeue,$buf,$outfile);

  if ($heap->{'options'}->{'copy'}->{'val'} eq 'Y') {
    $self->print_to_directory($heap,$backupqueue,$buf,$outfile);        
  }
}

## add an item to a directory ( use this for SENTLOG???)
##
sub print_to_directory {
  my $self    = shift; 
  my $heap    = shift;
  my $path    = shift;
  my $buf     = shift;
  my $outfile = shift;

  unless(open( OUT, ">>$path\\\\$outfile" )) {
    print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::print_to_directory() Error - unable to open file $path\\\\$outfile $!\r\n";
    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("error opening: $path\\\\$outfile");
      $self->{trace}->{write}->((caller(0))[1..3]);
    }

    return;
  }

  print OUT $buf;
  close(OUT);

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("sent data to: $path\\\\$outfile");
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  return;
}

## only called by hl7_charge.pm
##
sub set_all_siteconf_opts {
  my $self    = shift;
  my $type    = shift;
  my @site_columns = ();
     
  if ($type eq 'lynx') {
    @site_columns = qw(mailroot smtpserver smtpport gotecode gotchg gotbil gottxt name);      
  }

  foreach my $key (keys %{$self->{'data'}->{bilsites}}) {
    ## SET SITECONF HASH
    ##
    $self->{siteconfall}->{$key} = {IBEX::OE::load_site_settings( $key, @site_columns )};
  }
}

## find the ICD codes to process
## used by hl7_charge.pm
##
## find the ICD codes to process
## used by hl7_charge.pm
##
sub process_icdcodes {
  my $self    = shift;
  my $heap    = shift;
  my $outfile = shift;

  # Output trace message (if trace_on is 1)
  if ( $self->{ trace }->{ trace_on } ) {
    $self->{ trace }->{ add }->(
      sprintf( "\tprintformat processicdcodes counter: %s\n",
        @{ $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } } )
    );
  }

  # Process each DG1 segment
  my $buffer = q{};
  my $counter = 0;
  foreach my $dg1 ( @{ $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } } ) {
    $buffer .= $self->build_hl7( $heap, 'DG1', $counter++ );
  }

  # Output trace message (if trace_on is 1)
  if ( $self->{ trace }->{ trace_on } ) {
    $self->{ trace }->{ write }->( ( caller(0) )[ 1 .. 3 ] );
  }

  return $buffer;
}

## find the CPT codes to process
## used by hl7_charge.pm
##
sub process_cptcodes {
  my $self    = shift;
  my $heap    = shift;
  my $outfile = shift;


  my $buf;
  my $pr1ctr = 0;

  my $ftctr  = $heap->{'data'}->{'temp'}->{'ftctrout'};

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("\tprintformat processcptcodes counter: $self->{data}->{temp}->{cptcodesctr}\n");
  }

  while($self->{data}->{temp}->{cptcodesctr}) {
    $heap->{data}->{temp}->{cptcodesctr}--;
    if ($self->{'options'}->{'PR1segment'}->{'val'} eq 'Y') {
      $pr1ctr++;
      $buf .= $self->build_hl7($heap,'PR1',$pr1ctr);  
    } else {
      $ftctr++;
      $buf .= $self->build_hl7($heap,'FT1',$ftctr);                                     
      }

    if ($self->{'options'}->{'sendeachft1'}->{'val'} eq 'Y') {
      my $headerbuf = $self->build_header($heap,'chg'); 
      my $buffer = $headerbuf . $buf;
      $self->send_record($heap,$buffer,$outfile); 
      $self->_set_next_msgid($heap) unless(! $self->{data}->{temp}->{cptcodesctr});
      undef $buf; 
    }
  }

  $heap->{'data'}->{'temp'}->{'ftctrout'} = $ftctr;

  return $buf;
}

## find the SVC codes to process
## used by hl7_charge.pm
##
sub process_svccodes {
  my $self    = shift; 
  my $heap    = shift;
  my $outfile = shift;
  
  my $buf;
  my $ftctr = $heap->{'data'}->{'temp'}->{'ftctrout'};

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("\tprintformat svccodesctr counter: $self->{data}->{temp}->{svccodesctr}\n");
  }

  while($self->{data}->{temp}->{svccodesctr}) {
    $self->{data}->{temp}->{svccodesctr}--;
    $ftctr++;

    $buf .= $self->build_hl7($heap,'FT1',$ftctr);                 
    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("process_svccodes RETURNED FROM build_hl7:$buf");
    }              
      
     if($self->{'options'}->{'sendeachft1'}->{'val'} eq 'Y'){
       my $headerbuf = $self->build_header($heap,'chg'); 
       my $buffer = $headerbuf . $buf;
      $self->send_record($heap,$buffer,$outfile); 
      $self->_set_next_msgid($heap) unless(! $self->{data}->{temp}->{svccodesctr});
      undef $buf; 
    }              

  }
  
  $heap->{'data'}->{'temp'}->{'ftctrout'} = $ftctr;

  return $buf; 
}

## used by hl7charge.pm
##
sub process_height_weight {
  my $self = shift;
  my $heap = shift;
  my $type = shift;
  my $patdata = $self->{'data'}->{'fields'}->{'patient'};
  my $buf;
  my @itemsarray = ();
  
  push @itemsarray,'weight' if ($patdata->{'weight'} ne '');
  push @itemsarray,'height' if ($patdata->{'height'} ne '');

  my $ctr = 0;
  foreach my $key (@itemsarray) {
    if ($type eq 'group') {
      $ctr++;
        $self->{'data'}->{'fields'}->{'observation'}->[$ctr]->{'setid'} = $ctr;
         $self->{'data'}->{'fields'}->{'observation'}->[$ctr]->{'desc'} = 'BODY '.uc($key);
         my $value = $patdata->{$key};
         $value  =~ s/-//; # remove the '-' which indicates the value is an estimate
        $self->{'data'}->{'fields'}->{'observation'}->[$ctr]->{'value'} = $value || '0';    
        my $units = $key eq 'weight' ? 'kg' : 'cm';
        if ($patdata->{$key} =~ /-/) {
        $units .= "^".$self->{'options'}->{'estimate'}->{'val'};
      }
         $self->{'data'}->{'fields'}->{'observation'}->[$ctr]->{'units'} = $units;
         my $status = $patdata->{$key} =~ /-/ ? 'P' : 'F';
        $self->{'data'}->{'fields'}->{'observation'}->[$ctr]->{'status'} = $status;  
        $buf .= $self->build_hl7($heap,'OBX',$ctr); 
    } elsif ($type eq 'txt') {
      $ctr++;
        $self->{'data'}->{'fields'}->{'hgtwgt'}->[$ctr]->{'setid'} = $ctr;
         $self->{'data'}->{'fields'}->{'hgtwgt'}->[$ctr]->{'desc'} = 'BODY '.uc($key);
         my $value = $patdata->{$key};
         $value  =~ s/-//; # remove the '-' which indicates the value is an estimate
        $self->{'data'}->{'fields'}->{'hgtwgt'}->[$ctr]->{'value'} = $value || '0';    
        my $units = $key eq 'weight' ? 'kg' : 'cm';
        if ($patdata->{$key} =~ /-/) {
        $units .= "^".$self->{'options'}->{'estimate'}->{'val'};
      }      
         $self->{'data'}->{'fields'}->{'hgtwgt'}->[$ctr]->{'units'} = $units;
         my $status = $patdata->{$key} =~ /-/ ? 'P' : 'F';
        $self->{'data'}->{'fields'}->{'hgtwgt'}->[$ctr]->{'status'} = $status;  
        $buf .= $self->build_hl7($heap,'Z04',$ctr);                                                                                                                                
    } else {
      $ctr++;
        $self->{'data'}->{'fields'}->{$key}->{'setid'} = $ctr;
         $self->{'data'}->{'fields'}->{$key}->{'desc'} = 'BODY '.uc($key);
         my $value = $patdata->{$key};
         $value  =~ s/-//; # remove the '-' which indicates the value is an estimate    
        $self->{'data'}->{'fields'}->{$key}->{'value'} = $value || '0';    
        my $units = $key eq 'weight' ? 'kg' : 'cm';
        if ($patdata->{$key} =~ /-/) {
        $units .= "^".$self->{'options'}->{'estimate'}->{'val'};
      }      
         $self->{'data'}->{'fields'}->{$key}->{'units'} = $units;
         my $status = $patdata->{$key} =~ /-/ ? 'P' : 'F';
        $self->{'data'}->{'fields'}->{$key}->{'status'} = $status;  
        $buf .= $self->build_hl7($heap,'Z04',$ctr);            
      }
  } 
  
  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->("\tHeight/Weight BUF: $buf");
    $self->{trace}->{write}->((caller(0))[1..3]);
  }
    
  return $buf;           
}

## HL7 header - MSH, PID, PV1
##
sub build_header {
  my $self = shift;
  my $heap = shift;
  my $type = shift;

  my $patdata = $heap->{'data'}->{'fields'}->{'patient'};
  my @inssegs = defined($self->{'data'}->{'temp'}->{'chartaddons'}{'inssegs'}) 
                    ? @{$self->{'data'}->{'temp'}->{'chartaddons'}{'inssegs'} }
                    :();  
  my $headerbuf;

  my $systime = corelib::timestamp();
  $headerbuf  = $self->build_hl7($heap,'MSH');
  $headerbuf .= $self->build_hl7($heap,'EVN');  
  $headerbuf .= $self->build_hl7($heap,'PID');
  $headerbuf .= $self->build_hl7($heap,'PV1');
    
  if ( $self->{options}->{'gotins'}->{'val'} eq 'Y') {
    foreach my $line (@inssegs) {
      $headerbuf .= $line.CR;
    }
  }
   
  if($type eq 'txt'){
    $headerbuf .= $self->build_hl7($heap,'OBR');
  }

  return $headerbuf;
}

sub essence_file {
  my $self = shift;
  my $heap = shift;
  my $sendresult = shift;
  my $inssegs = $self->{'data'}->{'temp'}->{'chartaddons'}->{'inssegs'}; 
  my $patdata = $self->{'data'}->{'fields'}->{'patient'};
  my $buf = '';  
  my $outfile = $self->{'data'}->{'temp'}->{'patientfileformat1'};

  if($self->{'options'}->{'essenceformat'}->{'val'} eq 'HL7'){
    my $msg_type = 'ADT^A04^ADT_A04';
    my $systime  = corelib::timestamp_no_secs();  
    $buf  = 'MSH|^~\&|'.$self->{'options'}->{'sendapp'}->{'val'}.'|'.$self->{'data'}->{'bilsites'}{$patdata->{'site'}}.'|'.$self->{'options'}->{'recapp'}->{'val'}.'|'.$self->{'data'}->{'bilsites'}{$patdata->{'site'}}.'|'.$systime.'||'.$msg_type.'|'.$self->{'ibex'}.'|'.$self->{'options'}->{'hl7prodflag'}->{'val'}.'|'.$self->{'options'}->{'versionflag'}->{'val'}.'|'.CR;
    $buf .= "EVN||$systime|||||||".CR;
    $buf .= "PID||$patdata->{'person'}|$patdata->{'medrec'}^^^$self->{'data'}->{'bilsites'}{$patdata->{'site'}}^MR||$patdata->{'name'}^$patdata->{'fname'}||$patdata->{'dob'}|$patdata->{'gender'}||$patdata->{'race'}|$patdata->{'addr1'}^$patdata->{'addr2'}^$patdata->{'city'}^$patdata->{'state'}^$patdata->{'zip'}||$patdata->{'phone'}||$patdata->{'lang'}|||$patdata->{'acctnum'}^^^$self->{'data'}->{'bilsites'}{$patdata->{'site'}}^AN|$patdata->{'ssn'}".CR;
    $buf .= "PV1||$patdata->{'class'}||||||||||||||||||||||||||||||||||$patdata->{'exittype'}|$patdata->{'exitcode'}||$self->{'data'}->{'bilsites'}{$patdata->{'site'}}|||||$patdata->{'ibex'}|$patdata->{'exitdate'}|".CR; 
    foreach my $seg (@{ $inssegs }){ 
      $buf .= $seg.CR; 
    }          
    $buf .= 'PV2|||^'.$patdata->{'complaint'}.'|||||'.$patdata->{'ibex'}.'|'.$patdata->{'exitdate'}.'||||||||||||||'.$self->{'data'}->{'bilsites'}{$patdata->{'site'}}.'||||'.CR;
    #$buf .= $EB.$cr;
  } elsif ($self->{'options'}->{'essenceformat'} eq 'flatfile') {
    $outfile = $self->{'data'}->{'temp'}->{'sitefileformat1'};
    my $essenceheader = 'Hospital Name|Hospital Zip Code|Date of Visit|Time of Visit|Gender|Patient Age|Chief Complaint|Patient Zip Code|Discharge Diagnoses|Admission Status/Disposition|Medical Record No';
    if($patdata->{'ageunits'} ne 'Y'){
      $patdata->{'age'} = '0';
    }
    $buf = $self->{'data'}->{'bilsites'}{$patdata->{'site'}}.'|'.$self->{'options'}->{'zip'.$patdata->{'site'}}->{'val'}.'|'.$self->_format_time($patdata->{'ibex'},'date').'|'.$self->_format_time(substr($patdata->{'ibex'},8),'time').'|'.$patdata->{'gender'}.'|'.$patdata->{'age'}.'|'.$patdata->{'complaint'}.'|'.$patdata->{'zip'}.'|'.join(',',@{$self->{'data'}->{'icdlist'}}).'|'.$patdata->{'exitcode'}.'|'.$patdata->{'medrec'}."\n";    
  }

  $outfile .= '.txt';
  $self->send_record($heap,$buf,$outfile);  
  $sendresult = 'Y';  

  return $sendresult;
}

## build the time format for essences files
##
sub _format_time{
  my $self   = shift;
  my $string = shift;
  my $type   = shift;

  my $datestr = '';
  if ( ($string =~ /\D/ || length($string) < 4) || ($type !~ /date/ && $type !~ /time/) ) {
    return '';
  }

  if ($type =~ /date/) {
    $datestr = substr($string,4,2).'/'.substr($string,6,2).'/'.substr($string,0,4);
    $string  = substr($string,8);
  }

  if ($type =~ /time/) {
    $datestr .= ' ' if ($type =~ /date/);
    $datestr .= substr($string,0,2).':'.substr($string,2,2);
    $datestr .= ':'.substr($string,4,2) if (length($string) == 6);
  }

  return $datestr;      
}

## sends the buffer record to an output file
##
sub send_record {
  my $self = shift;
  my $heap = shift;
  my $buf  = shift; 
  my $outfile = shift;

#  my $ESSENCEHEADER = $self->{'essenceheader'};
#  if($self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET') {      
#    if($self->{'options'}->{'essenceformat'}->{'val'} eq 'flatfile' && 
#       ! -e $self->{'data'}->{'sourcequeue'}.$IBEX::DIR.$outfile){
#      open( OUT, "> ".$self->{'data'}->{'sourcequeue'}.$IBEX::DIR.$outfile) 
#          || $heap->{logger}->add_info($heap->{message_id},'error printing header '.$outfile);
#      print OUT $ESSENCEHEADER,"\n";
#      close(OUT);
#      if( $self->{'options'}->{'copy'}->{'val'} eq 'Y' && 
#          ! -e $self->{'data'}->{'backupqueue'}.$IBEX::DIR.$outfile){
#        open ( OUTBK, "> ".$self->{'data'}->{'backupqueue'}.$IBEX::DIR.$outfile ) 
#             || $heap->{logger}->add_info($heap->{message_id},'error printing backup header '.$outfile);
#        print OUTBK $ESSENCEHEADER,"\n";
#        close(OUTBK);
#      }  
#    }  
#  }
   
  my $encodedbuf = $buf;

  if ($outfile =~ /\.HL7$/ ) {  
    $encodedbuf = CGI::escape($buf);
    my $ibex = $self->{'data'}->{'fields'}->{'patient'}->{'ibex'};
    $heap->{'data'}->{'files'}->{$outfile}->{$ibex}->{'message_id'}->{$heap->{'message_id'}} = '';
  } 

  $heap->{logger}->update_hl7($heap->{message_id}, $heap->{'path'}, {'raw_message' => $encodedbuf} );       
  
  if ($outfile =~ /\.HL7$/ ) {
    $buf = SB.$buf.EB.CR;  
  } else {
    $buf = $buf.CR;
   }

  my $sourcequeue = $heap->{queuelist}->{sourcequeue};
  my $backupqueue = $heap->{queuelist}->{backupqueue};

  $self->print_to_directory($heap,$sourcequeue,$buf,$outfile);

  if ($self->{'options'}->{'copy'}->{'val'} eq 'Y') {
    $self->print_to_directory($heap,$backupqueue,$buf,$outfile);        
  }

}

sub print_patdocs { ## consent forms
  my $self = shift;
  my $heap = shift;
  my $xml  = $heap->{data}->{temp}->{xmlchart};
  my $patdata = $heap->{'data'}->{'fields'}->{'patient'};
  my $ctr = 0;
  my $prefix = $xml->{'ibex_medical_chart'}->{'patient_documents'}->{'document'}; 
  foreach my $sig (@$prefix) {
    my $ctr++;
    my $ipath = $sig->{'desc'};
    #my $los  = $sig->{'id'};  # need to verify this if field is in xml
    $ipath   .= '_'.$ctr;
    my $encoding = $sig->{'data'}[0];
    $encoding =~ s/\x0D//g;
    $encoding =~ s/\x0A//g; 
    if ($self->{'options'}->{'docformat'}->{'val'} eq 'PDF') {
      my $decoded_contents = decode_base64($encoding);
      $ipath =~ s/'//g;
      $ipath =~ s/"//g;
      $ipath =~ s/ /_/g;
      my $patdocext1 = $self->{'data'}->{'temp'}->{'patientfileformat1'}.$self->{'options'}->{'patdocextension'}->{'val'}.'.'.$self->{'options'}->{'docformat'}->{'val'};
      $patdocext1    =~ s/\$\$DESCRIPTION\$\$/$ipath/g;
      my $outpat   =  $self->{'queuelist'}->{'sourcequeue'}.$IBEX::DIR.$self->{patientfileformat1}.$patdocext1;
      my $outpatbk =  $self->{'queuelist'}->{'backupqueue'}.$IBEX::DIR.$self->{patientfileformat1}.$patdocext1;
      if(open(PAT, "> $outpat")) {
        binmode PAT;
        print PAT $decoded_contents;
        close(PAT);
      } else {
        $self->{logger}->add_info($self->{message_id},'PE_4',"$outpat");                 
        }

      if ($self->{'options'}->{'copy'}->{'val'} eq 'Y') {
        if(open(PATBK, "> $outpatbk")) {
          binmode PATBK;
          print PATBK $decoded_contents;
          close(PATBK);
        } else {
          $self->{logger}->add_info($self->{message_id},'PE_4',"$outpatbk");                   
          }
      }    
    }
  }
}

## HIE Format processing alternate engine
##
## parameters
##   1. object
##   2. args ( hash ref 1 key/value pair)
##     a. heap / POE session $heap
##
## no return value
##
sub process_hie_alternate {
  my ( $self, $args ) = @_;

  my $heap     = $args->{'heap'};
  my $options  = $heap->{'options'};
  my $personid = $heap->{'full_personid'};

  ## Interface type retrieve
  ##
  if ( $options->{'interfacetype'}->{'val'} =~ /^r/i ) {
    $self->_save_patient_documents( 'heap' => $heap );

    ## delete trigger record
    ##
    if ( $options->{'interfacetype'}->{'val'} =~ /^r/i && -e "$heap->{'patient_trigger'}" ) {
          unless( unlink( $heap->{'patient_trigger'} ) ) {
            print STDERR '['.corelib::errortime().']'.__PACKAGE__."::process_hie_alternate() personID: $heap->{'personid'} -- Error - Failed to delete HIE trigger $heap->{'patient_trigger'}\r\n";
          }
    }

    eval {
      DBUpdates->new()->update_hie_tables($heap);
    };

    if ( $@ ) {
        print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::process_hie_alternate() Error - personID: $heap->{'personid'} - DBUpdates call Error $@\r\n";
    }
  }

  ## Interface type update post to repository
  ##
  if ( $options->{'interfacetype'}->{'val'} =~ /^u/i ) {

    my $receipt;
    my $ios_adapter;
    my $patient_object;
    my $document_object;

    my $error_code = 'Unknown';
    my $error_message;

    ## Web service endpoint third party interface engine
    ##
    my $endpoint = $options->{'engineendpoint'}->{'val'};

    eval {
      $ios_adapter = IOS::Adapter->new( 'ProductID'      => $heap->{'product_id'},
                                        'EngineEndpoint' => $endpoint );

      ## Create IOS::Patient object
      ##
      $patient_object = IOS::Patient->new( 
        'ID'          => $heap->{'full_personid'},
        'Gender'      => $heap->{'patient_info'}->{'gender'},
        'LastName'    => $heap->{'patient_info'}->{'lastname'},
        'FirstName'   => $heap->{'patient_info'}->{'firstname'},
        'DateOfBirth' => $heap->{'patient_info'}->{'dateofbirth'}
      );

      ## Create IOS::Document object
      ##
      $document_object = IOS::Document->new(  'MimeType' => 'text/xml', 'Content' => $heap->{'xml_content'} );
      $receipt = $ios_adapter->add_document( 'Patient' => $patient_object, 'Document' => $document_object );
    };

    ## $@ is a IOS::Exception object
    ##
    if ( $@ ) {
      $error_message = $@;

      if ( blessed( $@ ) && $@->isa('IOS::Exception') ) {
        $error_code    = $@->error_code;
        $error_message = $@->error_message;
      }

      print STDERR '['.corelib::errortime().']'.__PACKAGE__."::process_hie_alternate() personID: $heap->{'personid'} -- Error - Failed to add document returned code: $error_code message: $error_message\r\n";
      $heap->{'logger'}->add_info($heap->{'message_id'},'PE_113'," Failed for personId: $personid");
      $heap->{'logger'}->add_info($heap->{'message_id'},'PE_113'," Posting Error -- ".$error_code .':'. $error_message);
      return;
    }

    ## Add tracing entries
    ##
    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("personID: $personid -- XDS post");
      $self->{trace}->{add}->("\t## DOCUMENT ID ".$receipt->get('DocumentID')."\n\n");
      $self->{trace}->{add}->("\t## SUBMISSIONSET ID ".$receipt->get('SubmissionSetID')."\n\n");
      $self->{trace}->{add}->("\t## CONTENT ##\n$heap->{'xml_content'}\n\n");
      $self->{trace}->{write}->((caller(0))[1..3]);
    }

    ## Add log viewer entry
    ##
    my $logentry = uc($heap->{'code'}).' Document Posted To Repository PersonID: '.$heap->{'personid'}."<br>";
    $logentry   .= ' SubmissionSet UniqueID: '.$receipt->get('SetID').'<br>';
    $logentry   .= ' Document UniqueID: '.$receipt->get('DocumentID');
    $heap->{'logger'}->add_info( $heap->{'message_id'}, 'PM_59', $logentry );

    ## Remove patients ibex# queue file
    ##
    ## $heap->{'ibex_queue_file'} heap key/value created at core level
    ##    e.g. \\ibex\link\hie\SITE#\ibex#
    ##
    corelib::remove_file( $heap->{'ibex_queue_file'} );

    if ( $heap->{'patient_info'}->{'patient_disposition'} ne 'ARCHIVE' ) {
      ## Alert user if patient is not in Archive when posting document
      ##
      $heap->{'logger'}->add_info( $heap->{'message_id'}, 'PM_60', "personID: $heap->{'personid'} not in Archive" );
    }

    ## Remove patient with IOS::Adapter
    ##
    eval {
      $ios_adapter->remove_patient( 'Patient' => $patient_object );
    };

    ## $@ is a IOS::Exception object
    ##
    if ( $@ ) {
      $error_message = $@;

      if ( blessed( $@ ) && $@->isa('IOS::Exception') ) {
        $error_code    = $@->error_code;
        $error_message = $@->error_message;
      }

      print STDERR '['.corelib::errortime().']'.__PACKAGE__."::process_hie_alternate() personID: $heap->{'personid'} -- Error - Failed to remove patient via IOS::Adapter -- code: $error_code  message: $error_message\r\n";
    }
  }

  return;
}

## Standard HIE Format processing
##
## parameters
##  1. object
##  2. hash ref (POE $heap)
##
##  no return value
##
sub process_hie {
  my $self = shift;
  my $heap = shift;

  my $now      = localtime();
  my $options  = $heap->{'options'};
  my $personid = $heap->{'personid'};

  ## If interface type triage or update
  ##
  if ($options->{'interfacetype'}->{'val'} =~ /^(t|r)/i) {
    $self->_save_patient_documents( 'heap' => $heap );

    ## Only need to delete for triage not refresh
    ##
    if ($options->{'interfacetype'}->{'val'} =~ /^t/i &&
        -e "$heap->{'triagefile'}") {
      unless(unlink($heap->{'triagefile'})) {
        print STDERR "[$now] ".__PACKAGE__."::process_hie() Error - failed to delete HIE triage file $heap->{'triagefile'}\r\n";
      }
    }

    eval {
      DBUpdates->new()->update_hie_tables($heap);
    };

    if ( $@ ) {
        print STDERR "[$now] ".__PACKAGE__."::process_hie() Error - personID: $heap->{'personid'} - DBUpdates call Error $@\r\n";
    }
  }

  ## create file in sourcequeue for posting
  ##
  if ($options->{'interfacetype'}->{'val'} =~ /^u/i) {
    my $hie_object = HIE->new( {
                 'paths'       => $heap->{'paths'},
                 'options'     => $heap->{'options'},
                 'tls_config'  => $heap->{'temp'}->{'tls_config'},
                 'atna_config' => $heap->{'temp'}->{'atna_config'} 
    } );

    if ($self->{trace}->{trace_on}) {
      ## set trace object on HIE object if enabled
      ##
      $hie_object->{'trace'}->{'traceon'} = 1;
      $hie_object->{'trace'} = $heap->{'msgtrace'};
    }

    if ($options->{'atnaenabled'}->{'val'} =~ /^y/i) {
      if ( $hie_object->atna_error() ) {
        if ( $hie_object->atna_error_code() ) {
          $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111','Critical - '.$hie_object->atna_error());
        } else {
          $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111',$hie_object->atna_error());
          }
        $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111',"No documents posted to repository");

        return;
      }
    }

    ## Add tracing to dump metadata and xml contents
    ##
    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("\t## METADATA ##\n$heap->{'provider_metadata'}\n\n");
      $self->{trace}->{add}->("\t## CONTENT ##\n$heap->{'xmlcontent'}\n\n");
      $self->{trace}->{add}->("\t## CONTENT TYPE ##\n$heap->{'provider_content_type'}\n\n");
      $self->{trace}->{add}->("\tSOAP ACTION: ProvideAndRegisterDocumentSet-b\n");
      $self->{trace}->{write}->((caller(0))[1..3]);
    }

    ## Merge content with metadata
    ##
    $heap->{'provider_metadata'} =~ s/##DOCUMENT_CONTENT##/$heap->{'xmlcontent'}/;
    my $pix_list = $heap->{'temp'}->{'pix_list'};

    ## add content type
    ##
    $hie_object->set_pnr_content_type($heap->{'provider_content_type'});

    my $results;

    if (defined $pix_list) {
      my $temp_provider_metadata = $heap->{'provider_metadata'};
      $heap->{'temp'}->{'multi_pix'} = (scalar(@{$pix_list}) ? 1 : 0);
      my @pix_ids;
      for my $pix ( @{$pix_list}) {
        ## The $domain value is a manual escaped of the 
        ## & to &amp; for provide and register upload
        ##
        my $domain = $pix->{'domain'};
        $domain    =~ s/&/&amp;/g unless ($domain =~ /&amp;/);
        $domain    =~ m/&amp;(.*)&amp;/;
        
        $heap->{'temp'}->{'domain_oid'} = $1;
        $heap->{'personid'} = $pix->{'pixid'};

        ## this accounts for the namespace to be attached 
        ## to the patient id string or if it should be removed
        ##
        if ($options->{'pixnamespaceid'}->{'val'} eq 'N') {
          my (undef,$oid,$iso) = split(/&amp;/,$domain,3);
          $domain = '&amp;'.$oid.'&amp;'.$iso;
        }

        my $source_patient_id = $pix->{'pixid'}.'^^^'.$domain;
        push @pix_ids, $source_patient_id;
        if ($self->{trace}->{trace_on}) {
          print STDERR "[$now] ".__PACKAGE__."::process_hie() Error - source_patient_id for PIX: $source_patient_id\r\n";
          $self->{trace}->{add}->("source_patient_id for PIX: $source_patient_id");
          $self->{trace}->{write}->((caller(0))[1..3]);
        }
        $heap->{'provider_metadata'} =~ s/###MULTIPLE_OID_HOLDER###/$source_patient_id/g;

        ## add PnR XDS query type
        ##
        $hie_object->set_xds_query($heap->{'provider_metadata'});

        $results = $hie_object->send_request( $heap->{'personid'},$heap->{'options'},0,PNR,0,
                      $heap->{'temp'}->{'domain_oid'},
                      $heap->{'submission_set_unique_id'}
        );
        
        if ( $hie_object->atna_error() ) {
          if ( $hie_object->atna_error_code() ) {
            $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111','Critical - '.$hie_object->atna_error());
          } else {
            $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111',$hie_object->atna_error());
            }
          last;
        }

        last if (defined $results);
        $heap->{'provider_metadata'} = $temp_provider_metadata;
      }

      if(scalar(@pix_ids)) {
        $personid .= ' ('.join (', ', @pix_ids).')';
      }

      if ($self->{trace}->{trace_on}) {
        print STDERR "[$now] ".__PACKAGE__."::process_hie() Error - multi_pix_error for PIX: $heap->{'temp'}->{'multi_pix_error'}\r\n";
      }

      unless ( defined $results ) {
        $heap->{'logger'}->add_info($heap->{'message_id'},'PE_113'," Failed for personId: $personid");
        for my $query_error ( split/\n/,$hie_object->get_query_errors() ) {
          my ($code, $error) = split/\:\:/,$query_error;
          $heap->{'logger'}->add_info($heap->{'message_id'},'PE_113'," multi pix entries XDS Error -- $error");
          if ($self->{trace}->{trace_on}) {
            print STDERR "[$now] ".__PACKAGE__."::process_hie() Error - multiple pix posting personid: $personid -- ErrorCode: $code  Error: $error\r\n";
          }
        }
        return;
      }

    } else {
      delete $heap->{'temp'}->{'domain_oid'};

      ## add PnR XDS query type
      ##
      $hie_object->set_xds_query($heap->{'provider_metadata'});

      $results = $hie_object->send_request( $heap->{'personid'}, $heap->{'options'},0,PNR,0, 
                    $options->{'idtype'}->{'val'},
                    $heap->{'submission_set_unique_id'}
      );
 
      if ( $hie_object->atna_error() ) {
        if ( $hie_object->atna_error_code() ) {
          $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111','Critical - '.$hie_object->atna_error());
        } else {
          $heap->{'logger'}->add_info($heap->{'message_id'},'PE_111',$hie_object->atna_error());
          }
      }

      unless ( defined $results ) {
        $heap->{'logger'}->add_info($heap->{'message_id'},'PE_113'," Failed for personId: $personid");
        for my $query_error ( split/\n/,$hie_object->get_query_errors() ) {
          my ($code, $error) = split/\:\:/,$query_error;
          $heap->{'logger'}->add_info($heap->{'message_id'},'PE_113'," XDS Error -- $error");
          if ($self->{trace}->{trace_on}) {
            print STDERR "[$now] ".__PACKAGE__."::process_hie() Error - XDS posting personid: $personid -- ErrorCode: $code  Error: $error\r\n";
          }
        }
        return;
      }
      }

    if ($self->{trace}->{trace_on}) {
      $self->{trace}->{add}->("\t## XDS RESULTS ##\n$results\n\n");
      $self->{trace}->{add}->("personID: $personid -- Successful XDS post");
      $self->{trace}->{write}->((caller(0))[1..3]);
      print STDERR "[$now] ".__PACKAGE__."::process_hie() personID: $personid -- Successful XDS post $results\r\n";
    }

    ## Successful post
    ##
    my $logentry = { 
      'personid' => uc($heap->{'code'}).' Document Posted To Repository personId: '.$personid,
      'subsetid' => ' SubmissionSet UniqueID: '.$heap->{'submission_set_unique_id'},
      'docsetid' => ' Document UniqueID: '.$heap->{'document_unique_id'}
    };

    for my $key (keys %{$logentry}) {
      $heap->{'logger'}->add_info($heap->{'message_id'},'PM_59',$logentry->{$key});
    }

    ## Remove queue file
    ##
    my $queuefile = $heap->{queuelist}->{queue}."\\\\".$heap->{'msh_site'}."\\\\".$heap->{'current_ibex'};
    corelib::remove_file("$queuefile");
  }

  return;
}

## This method will write the xmlfile out to disk
## Used with HIE triage, refresh and retrieve interface
##
## parameters 2
##   1. object
##   2. args ( hash 1 key/value pair )
##     a. heap / POE session heap
##
##  no return
##
sub _save_patient_documents {
  my ( $self, %args ) = @_;

  my $heap    = $args{'heap'};

  my $options = $heap->{'options'};
  my $now     = localtime();

  my $ibex      = $heap->{ 'ibex' } || $heap->{ 'patient_info' }->{ 'ibex' };
  my $acctnum   = $heap->{ 'acctnum' };
  my $personid  = $heap->{ 'personid' };
  my $results   = $heap->{ 'document_results' }->{ $personid };
  my $directory = $heap->{ 'directory' };

  my $tped_parser = TPED::Parse->new( 'interface_type' => 'hie' );

  $heap->{'parser_results'} = {};

  my $allfilenames;

  ## Create TPED::Patient object
  ##
  my $tped_patient = TPED::Patient->new(
                                        'acctnum' => $acctnum,
                                        'site'    => $heap->{ 'msh_site' },
                                        'ibex'    => $ibex,
                                       );

  for my $ref (@{$results}) {
    next unless(defined $ref);

    my $docid          = $ref->{'docid'};
    my $file_timestamp = corelib::timestamp();
    my $filename       = $docid;
    my $filepath       = $heap->{'directory'} . $filename . '.xml';

    ## make sure not a duplicate filname 
    ##
    if ( -e "$filepath" ) {
      my $ctr = 1;
      while (1) {
        last if $ctr > 99;
        $filename = $docid . '_' . $ctr;
        $filepath = $heap->{'directory'} . $filename . '.xml';
        unless ( -e "$filepath" ) {
          $filename .= '.xml';
          last;
        }
        $ctr++;
      }
    } else {
        $filename = $docid . '.xml';
      }
    my $document_object;
    eval {
      $document_object = $tped_parser->parse(
                                              'xml_content' => $ref->{ 'content' }
                                            );

      $heap->{'parser_results'}->{$docid} = $document_object->get_parsed_document();

      ## If problem list is enabled for this site then add problem list to pulsecheck
      ##
      my $org = IBEX::Org->new( $heap->{ 'msh_site'} );
      if ( $org->get_org_option( IBEX::OrgOptions::PROBLEM_LIST() ) eq 'Y' ) {
        ## Add Problem List entries
        ##
        if ( ref $document_object->get_problems() eq 'ARRAY' ) {
          ## Create TPED::ProblemListFactory object
          ##
          my $problemlist_factory = TPED::ProblemListFactory->new(
                                                                   'interface_type' => 'ccd',
                                                                   'mapping'        => $document_object,
                                                                   'patient'        => $tped_patient,
                                                                 );
          $problemlist_factory->create_ccd();
        }
      }
    };

    ## $@ could be a TPED::Exception object
    ##
    if ( $@ ) {
      my $error_message = $@;

      if ( blessed( $@ ) && $@->isa('TPED::Exception') ) {
        $error_message = $@->error_message;
      }
      $heap->{'logger'}->add_info( $heap->{'message_id'}, 'PE_111', $error_message );
      print STDERR "[$now] " . __PACKAGE__ . '::_save_patient_documents() Error - failure ' . "$error_message personid $heap->{'personid'} for docid $docid\r\n";
    }

    eval{
      $document_object->save(
                             'directory' => $directory,
                             'file_name' => $filename,
                             'personid'  => $personid,
                             'content'   => $ref->{ 'content' }
                            );
  
    };
        
    if ( $@ ) {
      $heap->{'logger'}->add_info($heap->{'message_id'},'PM_111',"Failed to create $filepath");
      print STDERR "[$now] ".__PACKAGE__."::_save_patient_documents() Error - failed to create $filepath " . $@->error_message() . " personid $heap->{'personid'} for docid $docid\r\n";
      next;
    }

    $allfilenames .= $filename.', ' unless($allfilenames =~ /$filename/i);
  }

  $allfilenames =~ s/\,\s+$//;
  $heap->{'logger'}->add_info($heap->{'message_id'},'PM_55'," [$allfilenames]");

  return;
}

## Creates a directory path
##
## parameters
##  1. object
##  2. directory path
##
##  returns 1 for success
##  returns 0 for failure
##
sub _create_directory {
  my $self = shift;
  my $dir  = shift;

  unless(-d "$dir") {
    eval{ mkpath("$dir"); };
    if ($@) {
      my $now = localtime();
      print STDERR "[$now] ".__PACKAGE__."::_create_directory() Error - Failed to create directory $dir\r\n";
      return 0;
    }
  }

  return 1;
}

## Used for removing special
## characters in file names
##
## parameters 2
##  1. object
##  2. string value
##
##  returns string value modified
##
sub _file_val {
  my $self = shift;
  my $val  = shift;

  return $val if ( $val lt ' ' );

  $val =~ tr/\:\|\"\'\*\?\<\>\|\/\\//d; 

  return $val;
}

1;
