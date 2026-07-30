#!/usr/bin/perl -w
use strict;

use File::Find;
use Test::Harness;

use constant TEST_DIRECTORY => '..';


my @test_files = qw(
	TransferTool_POE_Component.t
	TransferTool_generic_transfer.t
	TransferTool_triggerxml_transfer.t
	TransferTool_POE_Queue.t
	TransferTool_POE_Base.t
	TransferTool_Config_Interface.t
	TransferTool_Util.t
	TransferTool_Trigger_Generic.t
	TransferTool_SessionInfo.t
	TransferTool_Logger.t
	TransferTool_Config.t
        TransferTool_Trigger_AllergyHomeMedication.t
        TransferTool_Trigger_Instructions.t
        TransferTool_Trigger_GenericXML.t
        TransferTool_Trigger_ProblemList.t
        TransferTool_Trigger_BedTransfer.t
		TransferTool_Trigger_HIEProvideAndRegister.t
		TransferTool_hie_transfer.t
);

runtests(@test_files);

