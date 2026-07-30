use strict;

# Package: IBEX::MasterPage::Constants
#
# Purpose: Constants for IBEX::MasterPage objects
#
# Usage:   The constants will be in the IBEX::MasterPage::Constants namespace by default
#          If it is safe to export all constants to the calling namespace, do:
#              use IBEX::MasterPage::Constants qw(:all);

package IBEX::MasterPage::Constants;

use base 'IBEX::Constants';

use constant {

    # !DOCTYPE for HTML 4
    DOCTYPE_FRAMESET_4     => '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01 Frameset//EN" "http://www.w3.org/TR/html4/frameset.dtd">',
    DOCTYPE_STRICT_4       => '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01//EN" "http://www.w3.org/TR/html4/strict.dtd">',
    DOCTYPE_TRANSITIONAL_4 => '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">',
    DOCTYPE_HTML_5         => '<!doctype html>',

    # HTTP Content type constants
    HTTP_CONTENT_HTML     => "Content-type: text/html; charset=ISO-8859-1",
    HTTP_CONTENT_HTML_5   => "Content-type: text/html; charset=UTF-8",
    HTTP_CONTENT_TEXT     => "Content-type: text/plain",
    HTTP_CONTENT_XML      => "Content-type: text/xml",
    HTTP_CONTENT_JSON     => "Content-type: application/json",
    HTTP_CONTENT_DOWNLOAD => "Content-type: application/x-download\nContent-Disposition:attachment;filename=",

    # HTTP No caching header
    HTTP_NO_CACHE => "Cache-Control: no-cache, no-store, must-revalidate\nPragma: no-cache\nExpires: 0",

    # HTTP header to force IE Compatibility mode
    HTTP_IE_EDGE   => "X-UA-Compatible: IE=Edge",
    HTTP_IE_QUIRKS => "X-UA-Compatible: IE=5",

    # Default font size
    DEFAULT_FONTSIZE => 12,

    # Default stylesheet number
    DEFAULT_STYLESHEET => 1,

    # Default site to lookup org root
    DEFAULT_SITE => 1,

    # Login screens
    LOGIN_SCREEN  => 'ibex23',
    LOGIN_HANDLER => 'ibex24',

    # increment to make browsers refresh cache for favicon
    FAVICON_VERSION => 4,
	
	# Appliction name for browser tab display
	APPLICATION_NAME => "PulseCheck ED",

    # Handlebars template path
    TEMPLATE_PATH => 'root/res/templates/',

    # DEV cache flag
    DEV_CACHE => 'dev/cache.txt',
	
	## Google Analytics custom dimensions
	# PC-24519: Below code was part of an attempt to send site name dimension to Google Analytics.  In the end, Perl changes were not necessry / not working
    #GA_DIMENSION_SITE_NAME => 'dimension1',
	#GA_DIMENSION_DATALAYER_SITE_NAME => 'siteName',

    COPYRIGHT_NOTICE => '<!-- Copyright 2019 Picis Clinical Solutions, Inc. (hereinafter referred to as “PulseCheck”). - All rights reserved. -->',
};

# Valid input keys for new
use constant INPUTS => [
    'idb',
    'page',
    'user',
    'drs',
    'site',
    'org',
    'ibex',
    'pat',
];

# Valid input keys for params
use constant PARAMS => {
    'body_class'        => { 'default' => 'norm' },
    'body_content'      => { 'default' => [] },
    'body_top'          => { 'default' => [] },
    'bottom'            => { 'default' => ['<a name="end"></a>'] },
    'cache'             => { 'default' => 1,                   'field'  => 'no_cache' },
    'called'            => { 'default' => 0 },
    'calendar'          => { 'default' => 0 },
    'current_patient'   => { 'default' => {
                               'IBEX'        => 'ibex',
                               'RCOPIA'      => 'rcopia',
                               'PAT.MEDREC'  => 'medrec',
                               'PAT.ACCTNUM' => 'acctnum',
                               'PAT.PERSON'  => 'person',
                               'PAT.SSN'     => 'ssn',
                               'PAT.DOB'     => 'dob',
                               'PAT.EPCS_ADDR_OK' => 'epcs_addr_ok',
                               'ADR.ADDR1'   => 'addr1',
                               'ADR.CITY'    => 'city',
                               'ADR.STATE'   => 'state',
                             }
                           },
    'doctype'           => { 'default' => '' },
    'editchecks'        => { 'default' => [] },
    'execute_js'        => { 'default' => [] },
    'fixed_header'      => { 'default' => '',                  'field'  => 'no_fixed_header' },
    'focus'             => { 'default' => '' },
    'html_header'       => { 'default' => 1,                   'field'  => 'no_html_header' },
    'header_content'    => { 'default' => [] },
    'javascript'        => { 'default' => [] },
    'keep_focus'        => { 'default' => '' },
    'namespace'         => { 'default' => '' },
    'onload'            => { 'default' => [] },
    'onselectstart'     => { 'default' => [] },
    'patbar_params'     => { 'default' => {} },
    'pulsecheck_header' => { 'default' => 1,                   'field'  => 'no_pulsecheck_header' },
    'refresh'           => { 'default' => '' },
    'resize'            => { 'default' => 'resizeFrames();',   'field'  => 'no_resize' },
    'screen_name'       => { 'default' => '' },
    'scroll'            => { 'default' => '' },
    'stylesheets'       => { 'default' => [] },
    'templates'         => { 'default' => [] },
    'toolbar'           => { 'default' => 1,                   'field'  => 'no_toolbar' },
    'unload'            => { 'default' => [] },
    'header_iframe'     => { 'default' => 1,                   'field'  => 'no_header_iframe' },
};

use constant PRELOAD_JS => "
    var keepopen = true;
    var currentPatient = {'IBEX':''};
    var currentSite = {'site':''};
";

# Datetime widget
use constant DATETIME_JS => "
    loadCSS('/tbuilder/htdocs/main/calendar/calendar-blue.css');
    loadJS('/client09.js');
    loadJS('/tbuilder/htdocs/main/calendar/calendar.js');
    loadJS('/tbuilder/htdocs/main/calendar/calendar-setup.js');
    validLangs = {'af':1,'al':1,'bg':1,'br':1,'ca':1,'da':1,'de':1,'du':1,'el':1,
                'en':1,'es':1,'fi':1,'fr':1,'hr':1,'hu':1,'it':1,'jp':1,'lt':1,
                'lv':1,'nl':1,'no':1,'pl':1,'pt':1,'ro':1,'ru':1,'si':1,'sk':1,
                'sp':1,'sv':1,'tr':1,'zh':1};

    var language = (navigator.userLanguage)? navigator.userLanguage : navigator.language;
    lang = language.substr(0,2);
    lang = (validLangs[lang] != undefined) ? lang : 'en';
    loadJS('/tbuilder/htdocs/main/calendar/lang/calendar-'+lang+'.js');
";

# Fixed Header css for IE and js
use constant FIXED_HEADER => q{
    <!--[if lt IE 9]>
    <style type="text/css">
        /*<![CDATA[*/
        @media screen {
            #fixed_header {
                position:absolute;
                _top: expression(eval(document.body.scrollTop));
            }
            #fixed_content {
                overflow: auto;
            }
            body {
                height:100%;
                overflow-y: hidden;
            }
        }
        /*]]>*/
    </style>
    <![endif]-->

    <script>
    function fixedHeader() {
        jQuery("#fixed_content").css("padding-top", jQuery('#fixed_header').height() + 5);
        return;
    }
    </script>
};

# Login pages
use constant LOGIN_PAGES => [
    LOGIN_SCREEN(),
    LOGIN_HANDLER(),
];

# Don't timeout these pages
use constant NO_TIMEOUT_PAGES => [
    'ibex00',
    'ibex07',
    'ibex11',
    'ibex4b',
    'ibex4c',
    'ibex5b',
    'ibex70',
    'ibex93',
    'teditor',
    @{LOGIN_PAGES()},
];

# Include client01.js for these pages
use constant JAVASCRIPT_PAGES => [
    'ibex09',
    'ibex10',
    'ibex19',
    'ibex2c',
    'ibex35',
    'ibex3a',
    'ibex4a',
    'ibex4b',
    'ibex4x',
    'ibex5a',
    'ibex5b',
];

# Allow caching on these pages
use constant CACHE_PAGES => [
    'ibex10',
    'rep03',
    'rep37',
    'med02',
    LOGIN_SCREEN(),
];

# Display EM Level for these pages
use constant EMLEVEL_PAGES => [
    'ibex34',
    'index',
    'ibex33',
];

# Patient pages that allow navigation without an Ibex number
use constant PATIENT_NO_IBEX_PAGES => [
    'ibex33',
];

# Display info for EM Level display
#   Level 4 is 0 because it means everything is ok (PulseCheck stores 0 for 'false')
use constant EM_DISPLAY => {
    '9' => { 'wording' => 'Bypass',  'class' => 'embypass' },
    '1' => { 'wording' => 'Level 1', 'class' => 'emlevel1' },
    '2' => { 'wording' => 'Level 2', 'class' => 'emlevel2' },
    '3' => { 'wording' => 'Level 3', 'class' => 'emlevel3' },
    '0' => { 'wording' => 'Level 4', 'class' => 'emlevel4' },
};

# Extra onload params to include
use constant ONLOAD_PARAMS => [
    'focus',
    'scroll',
    'fixed_header',
    'resize',
];

# Closing tags to hold for get_bottom
use constant STRIP_TAGS => [
    'html',
    'body',
    'div',
];

BEGIN {
    IBEX::Constants::setup_export();
}

1;
