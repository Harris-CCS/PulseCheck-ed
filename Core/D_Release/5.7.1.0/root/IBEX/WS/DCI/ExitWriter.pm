## Package: IBEX::WS::DCI::ExitWriter
##
## Purpose: Update the content for ExitWriter via a web service
##
## Routines: update_content
##           _convert_to_ps
##           _update_available_lanugages
##
## Tests:
package IBEX::WS::DCI::ExitWriter;

use strict;
use IBEX::Time;
use IBEX::Utils;

use HTML::HTMLDoc;
use HTML::TreeBuilder;
use LWP::Simple;
use REST::Client;
use XML::Twig;

use constant {
  NEEDS_CONTENT => 'Needs content',
  VENDOR_CODE   => 'M',
};

## Method: update_content
##
## Purpose: Check to see if we should get new content for a particular DCI and language, getting it if we can
##
## Parameters: 0 - a hash ref with the following:
##             db - an IBEX::DB object
##             id - the content ID (dis.alienkey)
##             org - an IBEX::Org object with cut_off_dats, root, and dci_web_url set
##             current_info - the current data we have for a specific instruction
##             languages - an array ref of codes for the languages we want to check on
##
## Returns: a hash ref with language => file name
sub update_content {
  my $data = shift;

  my $org = $data->{'org'};
  my $db = $data->{'db'};
  my $current_info = $data->{'current_info'};
  my @languages = @{$data->{'languages'}};

  my ($content_type_id, $content_id) = split '-', $data->{'id'};

  my $root = $org->get_field('root');

  my (@available_languages, %lang_to_file);

  foreach my $language (@languages) {
    ## If the content for this language doesn't need updated content, we don't need to update anything
    unless ($current_info->{$language} eq NEEDS_CONTENT) {
      $lang_to_file{$language} = $current_info->{$language};
      next;
    }

    my $path = $root . 'exit'
      . $IBEX::DIR
      . VENDOR_CODE
      . $IBEX::DIR
      . $language
      . $IBEX::DIR;
    IBEX::Utils::create_directory($path);

    ###################################################################################
    # Getting the response for a particular contentid
    ###################################################################################
    my $host = $org->get_field('dci_web_url');
    my $client = REST::Client->new( { host => $host . '/Content.svc' } );


    my $total_content_id = _make_content_id($content_type_id, $content_id, $language);

    my $result = $client->GET(qq[/GetContent?xmlRequest=<GetContent ContentTypeId="$content_type_id" ContentId="$total_content_id" IncludeBlocked="false" />])->responseContent();

    my $html_content;
    my $twig = XML::Twig->new(
      twig_handlers =>  {
        'ContentList/ContentObject/OtherLanguages/ContentObject/Language' => sub {
          my $code = $_->att('Code');
          ## keep track of the languages available for this DCI
          unless ($current_info->{$code}) {
            push @available_languages, $code;
          }
        },
        'ContentList/ContentObject/Content' => sub {
          $html_content = $_->sprint;
        },
      }
    );
    eval { $twig->parse($result) } || return;

    my $ps_file = IBEX::Time::timestamp_no_seconds() . '_' . $content_type_id . '-' . $total_content_id . '.ps';

    if ($html_content) {   
      ## Make sure the correct file name is in the dis table
      _convert_to_ps($host, $html_content, $path, $ps_file, $root);
      $db->execute("update dis set $language = ? where num = ?", $ps_file, $current_info->{'num'});
      $lang_to_file{$language} = $ps_file
    } 
    else {
      return;
    }   
    
  }


  return \%lang_to_file;
}


## Method: _convert_to_ps
##
## Purpose: Convert the HTML of the content to postscript
##
## Parameters: 0 - the host of the url (org.dci_web_url)
##             1 - the actual HTML content of the DCI
##             2 - the directory the DCI will be stored in
##             3 - the name of the postscript file
##             4 - the ibex root directory ($ROOT)
##
## Returns: None
sub _convert_to_ps {
  my $host = shift;
  my $html_content = shift;
  my $directory = shift;
  my $ps_file = shift;
  my $root = shift;
  my $temp_dir = $root . $IBEX::DIR . 'temp';
  ###########################################################################################
  # Downloading the image based on the imageid
  ###########################################################################################
  my $h = HTML::TreeBuilder->new_from_content($html_content);
  if ($h->find_by_tag_name('img')) {
    my @img = $h->find_by_tag_name('img');
    my $value;
    foreach my $image (@img) {
      $value = $image->attr('imageid');
    }
    getstore("$host/$value.img","$temp_dir/$value.img");

    #############################################################################################
    # Embedding the src image attribute in the html
    #############################################################################################

    my @img_before = $h->look_down('_tag','img');
    foreach my $img_attr ( @img_before)  {
      $img_attr->attr('_tag','img');
      $img_attr->attr('src',"$temp_dir/$value.img");
    }
  }

  my $temp_file = $root . $IBEX::DIR . 'temp' . $IBEX::DIR . 'dci' . time() . $IBEX::AUTH::USER . '.html';
  open my $tf, '>', $temp_file;
  print $tf $h->guts->as_HTML;
  close $tf;

  ## Set the path so it HTML::HTMLDoc will be able to find the executable
  local $ENV{'PATH'} = $ENV{'PATH'} . ';' . $root . $IBEX::DIR . 'utils' . $IBEX::DIR . 'htmldoc';

  my $htmldoc = HTML::HTMLDoc->new('mode' => 'file', 'tmpdir' => $temp_dir);
  $htmldoc->set_input_file($temp_file);
  $htmldoc->set_bodyfont('Times');
  $htmldoc->set_fontsize('11');
  $htmldoc->no_embed_fonts();
  $htmldoc->set_output_format('ps');
  $htmldoc->generate_pdf()->to_file($directory . $ps_file);

  return;
}

## Method: _make_content_id
##
## Purpose: Make the appropriate ContentId for a call, since they're inconsistent with how it's built
##
## Parameters: 0 - the ContentTypeId
##             1 - what we currently have for the ContentId
##             2 - the language we want to get
##
## Returns: The appropriate ContentId for an instruction, lab, or procedure
sub _make_content_id {
  my $content_type_id = shift;
  my $content_id = shift;
  my $language = shift;

  my $total_content_id;
  ## DCIs have a different id than procedures and tests
  if ($content_type_id == 82) {
    ## Tagalog is stupid, because it's the only one (as of 4/2014) that uses a code different than it's language code
    if ($language eq 'tgl') {
      $language = 'ta';
    }
    $total_content_id = $content_id . $language;
  }
  elsif ($language eq 'en') {
    $total_content_id = $content_id;
  }
  else {
    $total_content_id = $content_id . '_' . uc $language;
  }

  return $total_content_id;
}

1;