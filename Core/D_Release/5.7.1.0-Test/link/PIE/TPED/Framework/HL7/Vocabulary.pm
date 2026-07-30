###########################################################################
## CLASS HL7::Vocabulary
###########################################################################
package HL7::Vocabulary;

use HL7::Vocabulary::ActClass;
use HL7::Vocabulary::ActMood;
use HL7::Vocabulary::ActRelationshipType;
use HL7::Vocabulary::AddressPartType;
use HL7::Vocabulary::CalendarCycle;
use HL7::Vocabulary::ContextControl;
use HL7::Vocabulary::Currency;
use HL7::Vocabulary::EntityClass;
use HL7::Vocabulary::EntityDeterminer;
use HL7::Vocabulary::EntityNamePartQualifier;
use HL7::Vocabulary::EntityNamePartType;
use HL7::Vocabulary::EntityNameUse;
use HL7::Vocabulary::MediaType;
use HL7::Vocabulary::NullFlavor;
use HL7::Vocabulary::ParticipationType;
use HL7::Vocabulary::PostalAddressUse;
use HL7::Vocabulary::RoleClass;
use HL7::Vocabulary::SetOperator;
use HL7::Vocabulary::TelecommunicationAddressUse;
use HL7::Vocabulary::TimingEvent;
use HL7::Vocabulary::URLScheme;

my %domain = (
	'HL7::Vocabulary::ActClass'
			=> new HL7::Vocabulary::ActClass(),
	'HL7::Vocabulary::ActClass::ActClassComposition'
			=> new HL7::Vocabulary::ActClass::ActClassComposition(),
	'HL7::Vocabulary::ActClass::ActClassCondition'
			=> new HL7::Vocabulary::ActClass::ActClassCondition(),
	'HL7::Vocabulary::ActClass::ActClassContract'
			=> new HL7::Vocabulary::ActClass::ActClassContract(),
	'HL7::Vocabulary::ActClass::ActClassControlAct'
			=> new HL7::Vocabulary::ActClass::ActClassControlAct(),
	'HL7::Vocabulary::ActClass::ActClassDocument'
			=> new HL7::Vocabulary::ActClass::ActClassDocument(),
	'HL7::Vocabulary::ActClass::ActClassEntry'
			=> new HL7::Vocabulary::ActClass::ActClassEntry(),
	'HL7::Vocabulary::ActClass::ActClassExtract'
			=> new HL7::Vocabulary::ActClass::ActClassExtract(),
	'HL7::Vocabulary::ActClass::ActClassFinancialContract'
			=> new HL7::Vocabulary::ActClass::ActClassFinancialContract(),
	'HL7::Vocabulary::ActClass::ActClassObservation'
			=> new HL7::Vocabulary::ActClass::ActClassObservation(),
	'HL7::Vocabulary::ActClass::ActClassObservationSeries'
			=> new HL7::Vocabulary::ActClass::ActClassObservationSeries(),
	'HL7::Vocabulary::ActClass::ActClassOrganizer'
			=> new HL7::Vocabulary::ActClass::ActClassOrganizer(),
	'HL7::Vocabulary::ActClass::ActClassPublicHealthCase'
			=> new HL7::Vocabulary::ActClass::ActClassPublicHealthCase(),
	'HL7::Vocabulary::ActClass::ActClassROI'
			=> new HL7::Vocabulary::ActClass::ActClassROI(),
	'HL7::Vocabulary::ActClass::ActClassRoot'
			=> new HL7::Vocabulary::ActClass::ActClassRoot(),
	'HL7::Vocabulary::ActClass::ActClassSupply'
			=> new HL7::Vocabulary::ActClass::ActClassSupply(),
	'HL7::Vocabulary::ActClass::ActClinicalDocument'
			=> new HL7::Vocabulary::ActClass::ActClinicalDocument(),
	'HL7::Vocabulary::ActClass::ActContainer'
			=> new HL7::Vocabulary::ActClass::ActContainer(),
	'HL7::Vocabulary::ActMood'
			=> new HL7::Vocabulary::ActMood(),
	'HL7::Vocabulary::ActMood::ActMoodCompletionTrack'
			=> new HL7::Vocabulary::ActMood::ActMoodCompletionTrack(),
	'HL7::Vocabulary::ActMood::ActMoodIntent'
			=> new HL7::Vocabulary::ActMood::ActMoodIntent(),
	'HL7::Vocabulary::ActMood::ActMoodPredicate'
			=> new HL7::Vocabulary::ActMood::ActMoodPredicate(),
	'HL7::Vocabulary::ActMood::x_ActMoodDefEvn'
			=> new HL7::Vocabulary::ActMood::x_ActMoodDefEvn(),
	'HL7::Vocabulary::ActMood'
			=> new HL7::Vocabulary::ActMood(),
	'HL7::Vocabulary::ActMood::x_ActMoodDocumentObservation'
			=> new HL7::Vocabulary::ActMood::x_ActMoodDocumentObservation(),
	'HL7::Vocabulary::ActMood::x_ActMoodEvnOrdPrmsPrp'
			=> new HL7::Vocabulary::ActMood::x_ActMoodEvnOrdPrmsPrp(),
	'HL7::Vocabulary::ActMood::x_ActMoodIntentEvent'
			=> new HL7::Vocabulary::ActMood::x_ActMoodIntentEvent(),
	'HL7::Vocabulary::ActMood::x_ActMoodOrdPrms'
			=> new HL7::Vocabulary::ActMood::x_ActMoodOrdPrms(),
	'HL7::Vocabulary::ActMood::x_ActMoodOrdPrmsEvn'
			=> new HL7::Vocabulary::ActMood::x_ActMoodOrdPrmsEvn(),
	'HL7::Vocabulary::ActMood::x_ActMoodRqoPrpAptArq'
			=> new HL7::Vocabulary::ActMood::x_ActMoodRqoPrpAptArq(),
	'HL7::Vocabulary::ActMood::x_DocumentActMood'
			=> new HL7::Vocabulary::ActMood::x_DocumentActMood(),
	'HL7::Vocabulary::ActMood::x_DocumentEncounterMood'
			=> new HL7::Vocabulary::ActMood::x_DocumentEncounterMood(),
	'HL7::Vocabulary::ActMood::x_DocumentProcedureMood'
			=> new HL7::Vocabulary::ActMood::x_DocumentProcedureMood(),
	'HL7::Vocabulary::ActMood::x_DocumentSubstanceMood'
			=> new HL7::Vocabulary::ActMood::x_DocumentSubstanceMood(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipConditional'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipConditional(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipExcerpt'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipExcerpt(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipFulfills'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipFulfills(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipHasComponent'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipHasComponent(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipOutcome'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipOutcome(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipPertains'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipPertains(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipReason'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipReason(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipReplacement'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipReplacement(),
	'HL7::Vocabulary::ActRelationshipType::ActRelationshipSequel'
			=> new HL7::Vocabulary::ActRelationshipType::ActRelationshipSequel(),
	'HL7::Vocabulary::ActRelationshipType'
			=> new HL7::Vocabulary::ActRelationshipType(),
	'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipDocument'
			=> new HL7::Vocabulary::ActRelationshipType::x_ActRelationshipDocument(),
	'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntry'
			=> new HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntry(),
	'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntryRelationship'
			=> new HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntryRelationship(),
	'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipExternalReference'
			=> new HL7::Vocabulary::ActRelationshipType::x_ActRelationshipExternalReference(),
	'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPatientTransport'
			=> new HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPatientTransport(),
	'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPertinentInfo'
			=> new HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPertinentInfo(),
	'HL7::Vocabulary::AddressPartType::AdditionalLocator'
			=> new HL7::Vocabulary::AddressPartType::AdditionalLocator(),
	'HL7::Vocabulary::AddressPartType'
			=> new HL7::Vocabulary::AddressPartType(),
	'HL7::Vocabulary::AddressPartType::BuildingNumber'
			=> new HL7::Vocabulary::AddressPartType::BuildingNumber(),
	'HL7::Vocabulary::AddressPartType::DeliveryAddressLine'
			=> new HL7::Vocabulary::AddressPartType::DeliveryAddressLine(),
	'HL7::Vocabulary::AddressPartType::StreetAddressLine'
			=> new HL7::Vocabulary::AddressPartType::StreetAddressLine(),
	'HL7::Vocabulary::AddressPartType::StreetName'
			=> new HL7::Vocabulary::AddressPartType::StreetName(),
	'HL7::Vocabulary::CalendarCycle'
			=> new HL7::Vocabulary::CalendarCycle(),
	'HL7::Vocabulary::CalendarCycle::CalendarCycleOneLetter'
			=> new HL7::Vocabulary::CalendarCycle::CalendarCycleOneLetter(),
	'HL7::Vocabulary::CalendarCycle::CalendarCycleTwoLetter'
			=> new HL7::Vocabulary::CalendarCycle::CalendarCycleTwoLetter(),
	'HL7::Vocabulary::CalendarCycle::GregorianCalendarCycle'
			=> new HL7::Vocabulary::CalendarCycle::GregorianCalendarCycle(),
	'HL7::Vocabulary::ContextControl'
			=> new HL7::Vocabulary::ContextControl(),
	'HL7::Vocabulary::ContextControl::ContextControlAdditive'
			=> new HL7::Vocabulary::ContextControl::ContextControlAdditive(),
	'HL7::Vocabulary::ContextControl::ContextControlNonPropagating'
			=> new HL7::Vocabulary::ContextControl::ContextControlNonPropagating(),
	'HL7::Vocabulary::ContextControl::ContextControlOverriding'
			=> new HL7::Vocabulary::ContextControl::ContextControlOverriding(),
	'HL7::Vocabulary::ContextControl::ContextControlPropagating'
			=> new HL7::Vocabulary::ContextControl::ContextControlPropagating(),
	'HL7::Vocabulary::Currency'
			=> new HL7::Vocabulary::Currency(),
	'HL7::Vocabulary::EntityClass'
			=> new HL7::Vocabulary::EntityClass(),
	'HL7::Vocabulary::EntityClass::EntityClassContainer'
			=> new HL7::Vocabulary::EntityClass::EntityClassContainer(),
	'HL7::Vocabulary::EntityClass::EntityClassDevice'
			=> new HL7::Vocabulary::EntityClass::EntityClassDevice(),
	'HL7::Vocabulary::EntityClass::EntityClassLivingSubject'
			=> new HL7::Vocabulary::EntityClass::EntityClassLivingSubject(),
	'HL7::Vocabulary::EntityClass::EntityClassManufacturedMaterial'
			=> new HL7::Vocabulary::EntityClass::EntityClassManufacturedMaterial(),
	'HL7::Vocabulary::EntityClass::EntityClassMaterial'
			=> new HL7::Vocabulary::EntityClass::EntityClassMaterial(),
	'HL7::Vocabulary::EntityClass::EntityClassNonPersonLivingSubject'
			=> new HL7::Vocabulary::EntityClass::EntityClassNonPersonLivingSubject(),
	'HL7::Vocabulary::EntityClass::EntityClassOrganization'
			=> new HL7::Vocabulary::EntityClass::EntityClassOrganization(),
	'HL7::Vocabulary::EntityClass::EntityClassPlace'
			=> new HL7::Vocabulary::EntityClass::EntityClassPlace(),
	'HL7::Vocabulary::EntityClass::EntityClassRoot'
			=> new HL7::Vocabulary::EntityClass::EntityClassRoot(),
	'HL7::Vocabulary::EntityClass::State'
			=> new HL7::Vocabulary::EntityClass::State(),
	'HL7::Vocabulary::EntityClass::x_EntityClassDocumentReceiving'
			=> new HL7::Vocabulary::EntityClass::x_EntityClassDocumentReceiving(),
	'HL7::Vocabulary::EntityClass::x_EntityClassPersonOrOrgReceiving'
			=> new HL7::Vocabulary::EntityClass::x_EntityClassPersonOrOrgReceiving(),
	'HL7::Vocabulary::EntityDeterminer'
			=> new HL7::Vocabulary::EntityDeterminer(),
	'HL7::Vocabulary::EntityDeterminer::EntityDeterminerDetermined'
			=> new HL7::Vocabulary::EntityDeterminer::EntityDeterminerDetermined(),
	'HL7::Vocabulary::EntityNamePartQualifier'
			=> new HL7::Vocabulary::EntityNamePartQualifier(),
	'HL7::Vocabulary::EntityNamePartQualifier::OrganizationNamePartQualifier'
			=> new HL7::Vocabulary::EntityNamePartQualifier::OrganizationNamePartQualifier(),
	'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartAffixTypes'
			=> new HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartAffixTypes(),
	'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartChangeQualifier'
			=> new HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartChangeQualifier(),
	'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartMiscQualifier'
			=> new HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartMiscQualifier(),
	'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartQualifier'
			=> new HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartQualifier(),
	'HL7::Vocabulary::EntityNamePartType'
			=> new HL7::Vocabulary::EntityNamePartType(),
	'HL7::Vocabulary::EntityNamePartType::x_OrganizationNamePartType'
			=> new HL7::Vocabulary::EntityNamePartType::x_OrganizationNamePartType(),
	'HL7::Vocabulary::EntityNamePartType::x_PersonNamePartType'
			=> new HL7::Vocabulary::EntityNamePartType::x_PersonNamePartType(),
	'HL7::Vocabulary::EntityNameUse'
			=> new HL7::Vocabulary::EntityNameUse(),
	'HL7::Vocabulary::EntityNameUse::NameRepresentationUse'
			=> new HL7::Vocabulary::EntityNameUse::NameRepresentationUse(),
	'HL7::Vocabulary::EntityNameUse::OrganizationNameUse'
			=> new HL7::Vocabulary::EntityNameUse::OrganizationNameUse(),
	'HL7::Vocabulary::EntityNameUse::PersonNameUse'
			=> new HL7::Vocabulary::EntityNameUse::PersonNameUse(),
	'HL7::Vocabulary::MediaType::ApplicationMediaType'
			=> new HL7::Vocabulary::MediaType::ApplicationMediaType(),
	'HL7::Vocabulary::MediaType::AudioMediaType'
			=> new HL7::Vocabulary::MediaType::AudioMediaType(),
	'HL7::Vocabulary::MediaType::ImageMediaType'
			=> new HL7::Vocabulary::MediaType::ImageMediaType(),
	'HL7::Vocabulary::MediaType'
			=> new HL7::Vocabulary::MediaType(),
	'HL7::Vocabulary::MediaType::ModelMediaType'
			=> new HL7::Vocabulary::MediaType::ModelMediaType(),
	'HL7::Vocabulary::MediaType::MultipartMediaType'
			=> new HL7::Vocabulary::MediaType::MultipartMediaType(),
	'HL7::Vocabulary::MediaType::TextMediaType'
			=> new HL7::Vocabulary::MediaType::TextMediaType(),
	'HL7::Vocabulary::MediaType::VideoMediaType'
			=> new HL7::Vocabulary::MediaType::VideoMediaType(),
	'HL7::Vocabulary::NullFlavor::AskedButUnknown'
			=> new HL7::Vocabulary::NullFlavor::AskedButUnknown(),
	'HL7::Vocabulary::NullFlavor::NoInformation'
			=> new HL7::Vocabulary::NullFlavor::NoInformation(),
	'HL7::Vocabulary::NullFlavor'
			=> new HL7::Vocabulary::NullFlavor(),
	'HL7::Vocabulary::NullFlavor::Other'
			=> new HL7::Vocabulary::NullFlavor::Other(),
	'HL7::Vocabulary::NullFlavor::Unknown'
			=> new HL7::Vocabulary::NullFlavor::Unknown(),
	'HL7::Vocabulary::ParticipationType::ParticipationAncillary'
			=> new HL7::Vocabulary::ParticipationType::ParticipationAncillary(),
	'HL7::Vocabulary::ParticipationType::ParticipationIndirectTarget'
			=> new HL7::Vocabulary::ParticipationType::ParticipationIndirectTarget(),
	'HL7::Vocabulary::ParticipationType::ParticipationInformationGenerator'
			=> new HL7::Vocabulary::ParticipationType::ParticipationInformationGenerator(),
	'HL7::Vocabulary::ParticipationType::ParticipationInformationRecipient'
			=> new HL7::Vocabulary::ParticipationType::ParticipationInformationRecipient(),
	'HL7::Vocabulary::ParticipationType::ParticipationPhysicalPerformer'
			=> new HL7::Vocabulary::ParticipationType::ParticipationPhysicalPerformer(),
	'HL7::Vocabulary::ParticipationType::ParticipationTargetDevice'
			=> new HL7::Vocabulary::ParticipationType::ParticipationTargetDevice(),
	'HL7::Vocabulary::ParticipationType::ParticipationTargetDirect'
			=> new HL7::Vocabulary::ParticipationType::ParticipationTargetDirect(),
	'HL7::Vocabulary::ParticipationType::ParticipationTargetLocation'
			=> new HL7::Vocabulary::ParticipationType::ParticipationTargetLocation(),
	'HL7::Vocabulary::ParticipationType::ParticipationTargetSubject'
			=> new HL7::Vocabulary::ParticipationType::ParticipationTargetSubject(),
	'HL7::Vocabulary::ParticipationType'
			=> new HL7::Vocabulary::ParticipationType(),
	'HL7::Vocabulary::ParticipationType::ParticipationVerifier'
			=> new HL7::Vocabulary::ParticipationType::ParticipationVerifier(),
	'HL7::Vocabulary::ParticipationType::x_EncounterPerformerParticipation'
			=> new HL7::Vocabulary::ParticipationType::x_EncounterPerformerParticipation(),
	'HL7::Vocabulary::ParticipationType::x_InformationRecipient'
			=> new HL7::Vocabulary::ParticipationType::x_InformationRecipient(),
	'HL7::Vocabulary::ParticipationType::x_ParticipationAuthorPerformer'
			=> new HL7::Vocabulary::ParticipationType::x_ParticipationAuthorPerformer(),
	'HL7::Vocabulary::ParticipationType::x_ParticipationVrfRespSprfWit'
			=> new HL7::Vocabulary::ParticipationType::x_ParticipationVrfRespSprfWit(),
	'HL7::Vocabulary::PostalAddressUse'
			=> new HL7::Vocabulary::PostalAddressUse(),
	'HL7::Vocabulary::RoleClass::LicensedEntityRole'
			=> new HL7::Vocabulary::RoleClass::LicensedEntityRole(),
	'HL7::Vocabulary::RoleClass'
			=> new HL7::Vocabulary::RoleClass(),
	'HL7::Vocabulary::RoleClass::RoleClassAgent'
			=> new HL7::Vocabulary::RoleClass::RoleClassAgent(),
	'HL7::Vocabulary::RoleClass::RoleClassAssignedEntity'
			=> new HL7::Vocabulary::RoleClass::RoleClassAssignedEntity(),
	'HL7::Vocabulary::RoleClass::RoleClassAssociative'
			=> new HL7::Vocabulary::RoleClass::RoleClassAssociative(),
	'HL7::Vocabulary::RoleClass::RoleClassContact'
			=> new HL7::Vocabulary::RoleClass::RoleClassContact(),
	'HL7::Vocabulary::RoleClass::RoleClassDistributedMaterial'
			=> new HL7::Vocabulary::RoleClass::RoleClassDistributedMaterial(),
	'HL7::Vocabulary::RoleClass::RoleClassEmployee'
			=> new HL7::Vocabulary::RoleClass::RoleClassEmployee(),
	'HL7::Vocabulary::RoleClass'
			=> new HL7::Vocabulary::RoleClass(),
	'HL7::Vocabulary::RoleClass::RoleClassIngredientEntity'
			=> new HL7::Vocabulary::RoleClass::RoleClassIngredientEntity(),
	'HL7::Vocabulary::RoleClass::RoleClassInvestigationSubject'
			=> new HL7::Vocabulary::RoleClass::RoleClassInvestigationSubject(),
	'HL7::Vocabulary::RoleClass::RoleClassIsSpeciesEntity'
			=> new HL7::Vocabulary::RoleClass::RoleClassIsSpeciesEntity(),
	'HL7::Vocabulary::RoleClass::RoleClassLocatedEntity'
			=> new HL7::Vocabulary::RoleClass::RoleClassLocatedEntity(),
	'HL7::Vocabulary::RoleClass::RoleClassManufacturedProduct'
			=> new HL7::Vocabulary::RoleClass::RoleClassManufacturedProduct(),
	'HL7::Vocabulary::RoleClass'
			=> new HL7::Vocabulary::RoleClass(),
	'HL7::Vocabulary::RoleClass::RoleClassOntological'
			=> new HL7::Vocabulary::RoleClass::RoleClassOntological(),
	'HL7::Vocabulary::RoleClass::RoleClassPartitive'
			=> new HL7::Vocabulary::RoleClass::RoleClassPartitive(),
	'HL7::Vocabulary::RoleClass::RoleClassPassive'
			=> new HL7::Vocabulary::RoleClass::RoleClassPassive(),
	'HL7::Vocabulary::RoleClass'
			=> new HL7::Vocabulary::RoleClass(),
	'HL7::Vocabulary::RoleClass::RoleClassRoot'
			=> new HL7::Vocabulary::RoleClass::RoleClassRoot(),
	'HL7::Vocabulary::RoleClass::RoleClassServiceDeliveryLocation'
			=> new HL7::Vocabulary::RoleClass::RoleClassServiceDeliveryLocation(),
	'HL7::Vocabulary::RoleClass::RoleClassSpecimen'
			=> new HL7::Vocabulary::RoleClass::RoleClassSpecimen(),
	'HL7::Vocabulary::RoleClass::x_DocumentEntrySubject'
			=> new HL7::Vocabulary::RoleClass::x_DocumentEntrySubject(),
	'HL7::Vocabulary::RoleClass::x_DocumentSubject'
			=> new HL7::Vocabulary::RoleClass::x_DocumentSubject(),
	'HL7::Vocabulary::RoleClass::x_InformationRecipientRole'
			=> new HL7::Vocabulary::RoleClass::x_InformationRecipientRole(),
	'HL7::Vocabulary::RoleClass::x_RoleClassAccommodationRequestor'
			=> new HL7::Vocabulary::RoleClass::x_RoleClassAccommodationRequestor(),
	'HL7::Vocabulary::RoleClass::x_RoleClassCoverage'
			=> new HL7::Vocabulary::RoleClass::x_RoleClassCoverage(),
	'HL7::Vocabulary::RoleClass::x_RoleClassCoverageInvoice'
			=> new HL7::Vocabulary::RoleClass::x_RoleClassCoverageInvoice(),
	'HL7::Vocabulary::RoleClass::x_RoleClassCredentialedEntity'
			=> new HL7::Vocabulary::RoleClass::x_RoleClassCredentialedEntity(),
	'HL7::Vocabulary::RoleClass::x_RoleClassPayeePolicyRelationship'
			=> new HL7::Vocabulary::RoleClass::x_RoleClassPayeePolicyRelationship(),
	'HL7::Vocabulary::SetOperator'
			=> new HL7::Vocabulary::SetOperator(),
	'HL7::Vocabulary::TelecommunicationAddressUse'
			=> new HL7::Vocabulary::TelecommunicationAddressUse(),
	'HL7::Vocabulary::TelecommunicationAddressUse::AddressUse'
			=> new HL7::Vocabulary::TelecommunicationAddressUse::AddressUse(),
    'HL7::Vocabulary::TelecommunicationAddressUse::HomeAddressUse'
			=> new HL7::Vocabulary::TelecommunicationAddressUse::HomeAddressUse(),
    'HL7::Vocabulary::TelecommunicationAddressUse::WorkPlaceAddressUse'
			=> new HL7::Vocabulary::TelecommunicationAddressUse::WorkPlaceAddressUse(),
	'HL7::Vocabulary::TimingEvent'
			=> new HL7::Vocabulary::TimingEvent(),
	'HL7::Vocabulary::URLScheme'
			=> new HL7::Vocabulary::URLScheme(),
);

sub domain {
    my ($class) = @_;
    return $domain{$class};
}

sub defined_domain {
    my ($class) = @_;
    return exists $domain{$class};
}

sub defined_value {
    my ($class, $value) = @_;
    return defined($value)
        && $domain{$class}->defined_value($value);
}

1;
