use strict;

# Package: IBEX::MasterPage::Base
#
# Purpose: MasterPage object to draw default page headers
#
# Methods: body_js
#          external_files_js
#          fontsize
#          get_bottom
#          get_display
#          get_editcheck_body
#          get_em_level_bar
#          get_fixed_content_body
#          get_fixed_header_bar
#          get_header_hospital_name
#          get_header_time
#          get_header_user_name
#          get_html_body
#          get_html_head
#          get_html_outer
#          get_http_header
#          get_ie_mode
#          get_patient_bar
#          get_root
#          get_templates
#          get_title_bar
#          get_toolbar_bar
#          get_version
#          head_js
#          idb
#          javascript
#          loader_js
#          no_cache
#          page
#          strip_bottom
#          timeout_page
#          toolbar_links
#
# Test: IBEX_MasterPage_Base.t

package IBEX::MasterPage::Base;

use IBEX::AUTH;
use IBEX::DB;
use IBEX::Time;
use IBEX::RenderObject::Element;
use IBEX::MasterPage::Constants qw(:all);

use base 'IBEX::MasterPage';

# Method:  body_js
# Purpose: Create values for javascript to attach to the body tag
# Params:  none
# Returns: hashref of javascript actions
sub body_js {
  my $self = shift;
  my $body_js = {
    'onload' => 'loadJSfiles();',
  };
  if (my $unload = $self->unload) {
    $body_js->{'onbeforeunload'} = $unload;
  }
  if (my $keep = $self->keep_focus) {
    $body_js->{'onblur'} = $keep;
  }
  if (my $select = $self->onselectstart()) {
    $body_js->{'onselectstart'} = $select;
  }
  return $body_js;
}

# Method:  external_files_js
# Purpose: Create javascript for external files to load
# Params:  none
# Returns: js to load CSS and JS
sub external_files_js {
    my $self = shift;

    my $loader_js;
    foreach my $group ($self->stylesheets,$self->javascript) {
        if (!ref $group) {
            $loader_js .= $self->file_loader($group);
            next;
        }
        foreach my $file (keys %{$group}) {
            my $load = $group->{$file} =~ /load/;
            $loader_js .= $self->file_loader($file,$load);
        }
    }
    return $loader_js;
}

# Method:  fontsize
# Purpose: Get the default fontsize
# Params:  none
# Returns: fontsize
sub fontsize {
    return DEFAULT_FONTSIZE();
}

# Method:  get_bottom
# Purpose: Build html closing tags
# Params:  none
# Returns: html closing tags
sub get_bottom {
  my $self = shift;

  my $bottom = join "\n", $self->bottom();

  # bottom is being cleared intentionally to prevent double printing of closing html tags
  $self->{'_params'}->{'bottom'} = [];
  return $bottom;
}


# Method:  get_display
# Purpose: Build html opening tags (or full html if content_body or editchecks are set)
# Params:  none
# Returns: html opening tags
sub get_display {
    my $self = shift;

    $self->called(1);
    my $html;
    if (!$self->no_html_header) {
        $html = $self->get_http_header;
        if (my $doctype = $self->doctype) {
          $html .= $doctype . "\n";
        }
        $html .= COPYRIGHT_NOTICE() . "\n";
        $html .= $self->get_html_outer->get_html;
    }
    elsif (!$self->no_fixed_header) {
        $html = $self->get_fixed_header_bar->get_html;
        $html .= $self->get_fixed_content_body->get_html;
    }
    elsif ($self->editchecks) {
        $html = $self->get_editcheck_body->get_html;
        $html .= $self->get_bottom;
    }
    if ($self->bottom) {
        $html = $self->strip_bottom($html);
    }

    return $html;
}

# Method:  get_editcheck_body
# Purpose: Create a RenderObjectElement for the editcheck body
# Params:  none
# Returns: RenderObjectElement
sub get_editcheck_body {
    my $self = shift;
    my $body = IBEX::RenderObject::Element->new('div');

    $body->append_child('div', {
            'class'     => 'edit_check',
            'innerHTML' => 'Edit Check: '.$self->screen_name,
        });

    my $messages = $body->append_child( 'div', {
            'class'     => 'edit_check_message',
        });
    foreach my $message ($self->editchecks) {
        $messages->append_child('#text', {'text'=> $message});
        $messages->append_child('br');
    }

    $body->append_child('div', {
            'class'     => 'back',
            'children'  => [
                ['input', {
                    'class'   => 'back',
                    'type'    => 'button',
                    'value'   => 'Back',
                    'onClick' => 'window.history.go(-1);',
                }]
            ]
        });
    return $body;
}

# Method:  get_em_level_bar
# Purpose: Default place holder
# Params:  none
# Returns: none
sub get_em_level_bar {
    return;
}

# Method:  get_fixed_content_body
# Purpose: Create a RenderObjectElement for the fixed_content
# Params:  none
# Returns: RenderObjectElement
sub get_fixed_content_body {
    my $self = shift;

    my $filled = 0;
    my $body = IBEX::RenderObject::Element->new('div', {'id'=>'fixed_content'});
    $body->append_child('script', {'text'=>'fixedHeader();'});
    $body->append_child($self->get_templates());
    if ($self->editchecks) {
        $body->append_child($self->get_editcheck_body);
        $filled = 1;
    }
    elsif (my @top_content = $self->body_top) {
        foreach my $content (@top_content) {
            _append_content($body, $content);
        }
    }
    elsif (my @content = $self->body_content) {
        foreach my $content (@content) {
            _append_content($body, $content);
        }
        $filled = 1;
    }
    if ($filled) {
        $body->append_child('#text', {'text'=>$self->get_bottom});
    }

    return $body;
}

# Method:  get_fixed_header_bar
# Purpose: Create a RenderObjectElement for the fixed_header bar
# Params:  none
# Returns: RenderObjectElement
sub get_fixed_header_bar {
  my $self = shift;

  my $header = IBEX::RenderObject::Element->new('div', {
      'class' => 'fixed_header',
      'id'    => 'fixed_header',
    });

  if (!$self->no_pulsecheck_header) {
    if (!$self->no_header_iframe) {
      $header->append_child('iframe', {
        'class' => 'Header_ifrm',
        'id'    => 'ifram',
      });
    }

    if (!$self->no_toolbar()) {
      $header->append_child($self->get_title_bar);

      if (my $toolbar = $self->get_toolbar_bar) {
        $header->append_child($toolbar);
      }

      if (my $em_level = $self->get_em_level_bar) {
        $header->append_child($em_level);
      }
    }

    if (my $pat_bar = $self->get_patient_bar ) {
      $header->append_child($pat_bar);
    }
  }

  if (my @content = $self->header_content) {
    foreach my $content (@content) {
      if (!ref $content) {
        $content = IBEX::RenderObject::Element->new('#text', {'text'=>$content});
      }
      next if (ref $content ne 'IBEX::RenderObject::Element');
      $header->append_child($content);
    }
  }
  $self->no_fixed_header(1);

  return $header;
}

# Method:  get_header_hospital_name
# Purpose: Create an empty header bar element for hospital name
# Params:  none
# Returns: RenderObjectElement
sub get_header_hospital_name {
  return IBEX::RenderObject::Element->new('span',{
    'id'    => 'hospital_name',
    'class' => 'hospital_name',
  });
}

# Method:  get_header_time
# Purpose: Create the header bar time
# Params:  none
# Returns: RenderObjectElement
sub get_header_time {
  return IBEX::RenderObject::Element->new('a', {
    'id'        => 'header_time',
    'class'     => 'header_time',
    'title'     => 'Go to bottom of screen',
    'href'      => '#end',
    'innerHTML' => IBEX::Time::short_time(),
  });
}

# Method:  get_header_user_name
# Purpose: Create an empty header bar element for user name
# Params:  none
# Returns: RenderObjectElement
sub get_header_user_name {
  return IBEX::RenderObject::Element->new('span',{
    'id'    => 'user_name',
    'class' => 'user_name',
  });
}

# Method:  get_html_body
# Purpose: Create a RenderObjectElement for the html body
# Params:  none
# Returns: RenderObjectElement
sub get_html_body {
    my $self = shift;

    my $body = IBEX::RenderObject::Element->new('body', $self->body_js, {
            'class' => $self->body_class,
        });

    $body->append_child('a', {'name'=>'top'});

    if ($self->calendar) {
        $body->append_child('script', {
            'type' => 'text/javascript',
            'text' => DATETIME_JS(),
        });
    }

    if (!$self->no_fixed_header) {
        $body->append_child($self->get_fixed_header_bar);
        $body->append_child($self->get_fixed_content_body);
    }
    elsif ($self->editchecks) {
        $body->append_child($self->get_editcheck_body);
        $body->append_child('#text', {'text'=>$self->get_bottom});
    }
    return $body;
}

# Method:  get_html_head
# Purpose: Create a RenderObjectElement for the html header
# Params:  none
# Returns: RenderObjectElement
sub get_html_head {
    my $self = shift;
    my $head = IBEX::RenderObject::Element->new('head');

    foreach my $meta ($self->get_meta_tags()) {
      $head->append_child($meta);
    }
    $head->append_child('title', {'innerHTML'=>APPLICATION_NAME().' - '.$self->screen_name});
    $head->append_child('link', {'rel'=>'shortcut icon', 'href'=>'favicon.ico?v='.FAVICON_VERSION()});
    $head->append_child('meta', {'name'=>'viewport', 'content'=> "width=device-width, initial-scale=1"});

    foreach my $script ($self->google_analytics_js) {
        $head->append_child('script', $script);
    }

    foreach my $script ($self->head_js) {
        $head->append_child('script', {'type'=>'text/javascript'}, $script);
    }

    $head->append_child('style', {
            'text' => 'TABLE{font-size:'.$self->fontsize.'px;}',
            'type' => 'text/css',
        });

    $head->append_child('#text', {'text'=>FIXED_HEADER()});

    return $head;
}

# Method:  get_html_outer
# Purpose: Create the top html tag
# Params:  none
# Returns: html tag
sub get_html_outer {
    my $self = shift;

    my $html = IBEX::RenderObject::Element->new('html');

    if (my $ns = $self->namespace) {
        my ($field, $value) = split '=', $ns;
        $value =~ s/^"//;
        $value =~ s/"$//;
        $html->set_attribs({'xmlns:'.$field=>$value});
    }

    $html->append_child($self->get_html_head);
    $html->append_child($self->get_html_body);

    $self->no_html_header(1);
    return $html;
}

# Method:  get_http_header
# Purpose: Build the http header
# Params:  none
# Returns: http header string
sub get_http_header {
    my $self = shift;

    my @header;
    if ($self->no_cache) {
        push @header, HTTP_NO_CACHE();
    }
    if ($self->doctype() eq IBEX::MasterPage::Constants::DOCTYPE_HTML_5) {
      push @header, HTTP_CONTENT_HTML_5(), HTTP_IE_EDGE();
    }
    else {
      push @header, HTTP_CONTENT_HTML();
      require IBEX::OrgOptions;
      my $ie_mode = $self->get_ie_mode();
      if ($ie_mode eq IBEX::OrgOptions::IE_EDGE()) {
        push @header, HTTP_IE_EDGE();
      }
      elsif ($ie_mode eq IBEX::OrgOptions::IE_QUIRKS()) {
        push @header, HTTP_IE_QUIRKS();
      }
    }
    return join "\n", @header,'','';
}

# Method:  get_ie_mode
# Purpose: get default ie mode
# Params:  none
# Returns: default ie mode
sub get_ie_mode {
  my $self = shift;

  require IBEX::OrgOptions;
  return IBEX::OrgOptions::IE_DEFAULT();
}

sub get_meta_tags {
  my $self = shift;

  return unless $self->doctype() eq DOCTYPE_HTML_5;

  return (
    IBEX::RenderObject::Element->new('meta', {'charset' => 'UTF-8'}),
    IBEX::RenderObject::Element->new('meta', {'http-equiv' => 'Content-Type', 'content', 'text/html; charset=utf-8'}),
  );
}

# Method:  get_patient_bar
# Purpose: Return the patient bar
# Params:  0: IBEX::Patient::HeaderBar object
# Returns: RenderObjectElement
sub get_patient_bar {
    my $self = shift;
    my $header_bar = shift;

    return if !$header_bar;
    return IBEX::RenderObject::Element->new('div', {
            'id'       => 'patient_bar_span',
            'children' => [
                $header_bar->get_display(),
            ]
        });
}

# Method:  get_root
# Purpose: get ibex root for default site
# Params:  none
# Returns: ibex root
sub get_root {
  my $self = shift;
  return $self->idb()->select_row('SELECT root FROM org WHERE site=?',DEFAULT_SITE())->{'root'};
}

# Method:  get_templates
# Purpose: get div for js Handlebars templates
# Params:  none
# Returns: RenderObject::Element
sub get_templates {
  my $self = shift;

  my $all_templates = IBEX::RenderObject::Element->new('div', {
    'id'        => 'handlebars-templates',
    'class'     => 'cloaked',
  });
  if (my @templates = $self->templates()) {
    my $base_path = $self->get_root().TEMPLATE_PATH();

    foreach my $template (@templates) {
      my @path = split /[\.\/\\_]+/, $template;
      shift if $path[0] !~ /\S/;
      my $template_name = join '/', @path;

      # include all files in folder
      if ($path[-1] eq '*') {
        pop @path;
        my $path = join '/', @path;
        if (opendir my $dir, $base_path.$path) {
          while (my $file = readdir $dir) {
            if ($file =~ /^(.*)\.handlebars$/i) {
              push @templates, $path.'/'.$1;
            }
          }
          closedir $dir;
        }
        next;
      }

      # script tag for each template
      my $html;
      if (open my $file, $base_path.$template_name.'.handlebars') {
        my @file = <$file>;
        close $file;
        $html = join('', @file);
      }
      else {
        $html = '<!-- Could not open '.$template_name.' -->';
      }
      $template_name =~ s/\//_/g;
      $all_templates->append_child('script', {
        'type'      => 'text/x-handlebars',
        'id'        => $template_name,
        'innerhtml' => $html,
      });
    }
  }
  return $all_templates;
}

# Method:  get_title_bar
# Purpose: Create a RenderObjectElement for the PulseCheck title bar
# Params:  none
# Returns: RenderObjectElement
sub get_title_bar {
  my $self = shift;

  # the outer div
  my $bar = IBEX::RenderObject::Element->new('div', {
    'id'     => 'header_bar',
    'class'  => 'header_bar',
  });

  # hospital/user/time
  $bar->append_child('div', {
    'id'       => 'header_info',
    'class'    => 'header_info',
    'children' => [
      $self->get_header_user_name(),
      $self->get_header_hospital_name(),
      $self->get_header_time(),
    ]
  });

  # link for the logo
  $bar->append_child('div', {
    'id'       => 'header_logo',
    'class'    => 'header_logo',
    'children' => [
      ['a', {
        'title'  => 'Tracking Board',
        'target' => '_top',
        'href'   => '/index.mpex',
        'children' => [
          ['img', {
            'id'  => 'header_img',
            'src' => '/rmi/images/pulsecheck_logo.png',
          }]
        ]
      }]
    ]
  });

  # ccow object
  if ($self->ccow()) {
    $bar->append_child($self->get_ccow_object);
  }

  # screen name
  $bar->append_child('div', {
    'id'    => 'header_title',
    'class' => 'header_title',
    'children' => [
      ['span', {
        'id'        => 'page_title',
        'class'     => 'page_title',
        'innerHTML' => $self->screen_name(),
      }]
    ]
  });

  return $bar;
}

# Method:  get_toolbar_bar
# Purpose: Create a RenderObjectElement for the toolbar bar
# Params:  none
# Returns: RenderObjectElement
sub get_toolbar_bar {
    my $self = shift;

    my @links = $self->toolbar_links;
    return if !@links;
    return
        IBEX::RenderObject::Element->new('div', {
            'class'       => 'toolbar noPrint',
            'id'          => 'pulsecheck_top_toolbar',
            'onMouseOver' => 'out=false;',
            'onMouseOut'  => 'if(document.getElementById(\'all_link\')){if(!keepopen){all_dv_mo();}}',
            'children'    => \@links,
        });
}

# Method:  get_version
# Purpose: Get PulseCheck version number
# Params:  none
# Returns: mversion and version appended
sub get_version {
  my $self = shift;
  return $self->idb()->select_row('SELECT mversion+version AS ver FROM org WHERE site=?',DEFAULT_SITE())->{'ver'};
}

# Method:  head_js
# Purpose: Get js for the html head
# Params:  none
# Returns: list of js to load or run
sub head_js {
  my $self = shift;

  my $version = $self->get_version();
  my $asset_cache = $ENV{'ASSET_CACHE'} || 'PROD';

  if ($asset_cache eq 'DEV') {
    my $set;
    if (open my $dev_cache, $self->get_root().DEV_CACHE()) {
      chomp($set = <$dev_cache>);
      close $dev_cache;
    }
    if ($set !~ /\S/) {
      # Default to no cache
      $version .= time();
    }
    elsif ($set) {
      # Use entered value
      $version .= $set;
    }
    else {
      # 0 finds the last changed date
      my $latest_date;
      my $time = $^T;
      my @paths = ($self->get_root().'root');
      foreach my $path (@paths) {
        if (opendir my $dir, $path) {
          while (my $file = readdir $dir) {
            next if $file =~ /^\.+$/;
            my $pathfile = $path.'/'.$file;
            if (-d $pathfile) {
              next if $pathfile !~ /root[\\\/](javascript|res|tbuilder[\\\/]htdocs)/i;
              push @paths, $pathfile;
            }
            elsif ($pathfile =~ /\.(js|css|handlebars)$/) {
              my $days = -M $pathfile;
              my $date = int($time - ($days * 86400));
              if ($date > $latest_date) {
                $latest_date = $date;
              }
            }
          }
          closedir $dir;
        }
      }
      $version .= $latest_date;
    }
  }

  my @scripts = (
    {'src'=>'/res/assets/jquery-1.11.0.min.js'},
    {'src'=>'/res/assets/jquery-ui-1.10.4.min.js'},
    {'src'=>'/javascript/load.js?v='.$version},
    {'text'=>$self->loader_js().';'},
    {'text'=>'var require = {urlArgs:"v='.$version.'"};'},
    {'src'=>'/res/assets/require.js','data-main'=>'/res/javascript/require-data-main'},
    {'src'=>'/res/javascript/require-config.js?v=' . $version},
    {'src'=>'/javascript/utilities.js'},
    {'src'=>'/tbuilder/htdocs/main/template_admin.js'},
  );

  return @scripts;
}


sub google_analytics_js {
  my $self = shift;

  my @scripts = (
    ## Google Analytics tags
    #{'src' => 'https://www.googletagmanager.com/gtag/js?id=UA-93766488-1', 'async' => 1},
    #{'text' => "window.dataLayer = window.dataLayer || []; function gtag(){dataLayer.push(arguments);} gtag('js', new Date()); gtag('config', 'UA-93766488-1');"},

	## Google Tag Manager dataLayer
	# PC-24519: Below code was part of an attempt to send site name dimension to Google Analytics.  In the end, Perl changes were not necessry / not working
    #{'text' => "dataLayer = [];"},

    ## Google Tag Manager to remove the HIPAA fields
    {'text' =>
      "(function(w,d,s,l,i){w[l]=w[l]||[];w[l].push({'gtm.start':new Date().getTime(),event:'gtm.js'});var f=d.getElementsByTagName(s)[0],j=d.createElement(s),dl=l!='dataLayer'?'&l='+l:'';j.async=true;j.src='https://www.googletagmanager.com/gtm.js?id='+i+dl;f.parentNode.insertBefore(j,f);})(window,document,'script','dataLayer','GTM-TGN49VQ');"
    },
  );

  return @scripts;
}
# Method:  idb
# Purpose: Set and get IBEX::DB object
# Params:  0: IBEX::DB object (optional)
# Returns: IBEX::DB object
sub idb {
    my $self = shift;
    my $db = shift;

    if (!$self->{'idb'}) {
        $self->{'idb'} = IBEX::DB->allocate($db);
    }
    return $self->{'idb'};
}

# Method:  javascript
# Purpose: Set and get javascript files to load or queue
# Params:  0: hashref or array or arrayref (see IBEX::MasterPage::javascript
# Returns: list of js file hashrefs
sub javascript {
    my $self = shift;
    my @files = ref $_[0] eq ref [] ? @{$_[0]} :
                ref $_[0] eq ref {} ? ($_[0]) :
                                      @_;

    @files = $self->SUPER::javascript(@files);
    my $more_files = {
      'res/assets/jquery-1.11.0.min.js' => 'load',
      'javascript/reload.js'            => 'load',
      'help/Default.js'                 => 'queue',
    };

    if ($self->page_in_list(JAVASCRIPT_PAGES())) {
      $more_files->{'client01.js'} = 'load';
    }
    return ($more_files, @files);
}

# Method:  loader_js
# Purpose: Get javascript to run at onload
# Params:  none
# Returns: javascript string
sub loader_js {
    my $self = shift;

    my $loader = $self->external_files_js;
    $loader .= 'queueOnload("' . join(';', $self->onload_functions()) . '");'."\n";
    $loader .= PRELOAD_JS();
    $loader .= 'currentSite.site=' . $IBEX::AUTH::USER_SITE . ';';
    $loader .= join ';', $self->execute_js;

    return $loader;
}

# Method:  no_cache
# Purpose: Set no caching or find the cache settings
# Params:  0: boolean
# Returns: boolean
sub no_cache {
    my $self = shift;
    my $no_cache = shift;

    if ($self->SUPER::no_cache($no_cache) ||
        (
            # page is not in the cache list
            !$self->page_in_list(CACHE_PAGES()) &&
            # and request is not a post (cache report queries)
            $ENV{'REQUEST_METHOD'} ne 'POST'
        )) {
        return 1;
    }
    return;
}

# Method:  page
# Purpose: Set and get page name (defaults to $IBEX::AUTH::GLPAGE)
# Params:  0: page name (optional)
# Returns: page name
sub page {
  my $self = shift;
  my $page = shift;

  if ($page) {
    $self->{'page'} = $page;
  }
  elsif (!$self->{'page'}) {
    if ($IBEX::AUTH::GLPAGE) {
      $self->{'page'} = $IBEX::AUTH::GLPAGE;
    }
    else {
      require File::Basename;
      my $progname = File::Basename::basename( $0 );
      my ( $prog, $ext ) = split( /\./, $progname );
      $self->{'page'} = $prog;
    }
  }

  return $self->{'page'};
}

# Method:  strip_bottom
# Purpose: Remove the closing html tags and store them for get_bottom
# Params:  0: html
# Returns: html with open div,body,and html tags
sub strip_bottom {
    my $self = shift;
    my $html = shift;

    my @tags;
    foreach my $tag (@{STRIP_TAGS()}) {
        if ($html =~ s/(<\/$tag>)$//) {
            unshift @tags, $1;
        }
    }
    $self->bottom(@tags);
    return $html;
}

# Method:  timeout_page
# Purpose: Check if the page should timeout
# Params:  none
# Returns: boolean
sub timeout_page {
  my $self = shift;
  return !$self->page_in_list(NO_TIMEOUT_PAGES());
}

# Method:  toolbar_links
# Purpose: Place holder for no toolbar links
# Params:  none
# Returns: none
sub toolbar_links {
    return;
}

# Method:  _append_content
# Purpose: append content to an element
# Params:  0: the element that is having content appended
#          1: the content to append to the element
# Returns: none
sub _append_content {
  my $elem = shift;
  my $content = shift;

  if (!ref $content) {
    $content = IBEX::RenderObject::Element->new('#text', {'text'=>$content});
  }
  next unless ref $content eq 'IBEX::RenderObject::Element';
  $elem->append_child($content);
  return;
}

1;
