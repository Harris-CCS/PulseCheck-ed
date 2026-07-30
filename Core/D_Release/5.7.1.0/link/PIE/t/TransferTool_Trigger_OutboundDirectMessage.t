#!/usr/bin/perl
use strict;

use Test::More tests => 1;

use lib '..\..\..\root';
use_ok('TransferTool::Trigger::OutboundDirectMessage');
