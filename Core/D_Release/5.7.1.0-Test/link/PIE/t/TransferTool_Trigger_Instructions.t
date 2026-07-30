#!/usr/bin/perl
use strict;

use Test::More tests => 34;
use Test::Exception;
use File::Temp qw/ tempfile /;

# Add link\pie\modules and ibex\root\t to program
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use IBEX::DB;
use IBEX::Patient;

use XML::Simple;
use TestMethods;
use TransferTool::Constants qw(:all);

use constant DEFAULT_ARGUMENTS => {
  alias    => undef,
  instance => undef,
  logger   => undef,
  'type'   => undef,
  'db'     => undef
};

use constant TEST_ARGUMENTS => {
  'type' => 'UPDATE_INSTRUCTIONS',
  'db'   => undef,
  alias    => 'test',
  instance => 255,
  logger   => undef,
};

use_ok('TransferTool::Trigger::Instructions');
use_ok('TransferTool::Logger');

my $instructions;
lives_ok {
  $instructions = TransferTool::Trigger::Instructions->new();
}
'Constructor - No Arguments';
isa_ok( $instructions, 'TransferTool::Trigger::Instructions' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $instructions->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

# --- Verify getters/setters
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{ db } = IBEX::DB->create();
lives_ok {
  $arguments{ logger } =
      TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
};
foreach my $key ( keys %arguments ) {
  lives_ok { $instructions->$key( $arguments{ $key } ) }
  "Verifying Instructions::$key setter";
  is(
    $instructions->$key(),
    $arguments{ $key },
    "Verifying Instructions::$key getter"
  );
}

# --- Verify fails when trigger does not contain any valid entries
my $patient = get_test_patient( site => get_test_site() );
my $xml;
my $hashref = {
  patient    => $patient,
  message_id => 9999,
  pulsecheck_trigger     => blank_trigger_file(),
};

# --- Verify convert is successful when valid arguments are passed
lives_ok { $xml = $instructions->convert($hashref) }
'Calling Instructions::convert with invalid arguments (blank trigger file)';
is( $xml, undef, "Instructions::convert returned undef because of errors" );
is_deeply( [TransferTool::Trigger::Instructions::ERROR_EMPTY_TRIGGER_FILE()],
  $instructions->errors(), 'Checking no error returned.' );

# --- Verify convert is successful when valid arguments are passed
$hashref->{ pulsecheck_trigger } = valid_trigger_file();
delete $hashref->{ trigger_id };
lives_ok { $xml = $instructions->convert($hashref) }
'Calling Instructions::convert with valid arguments (hashref)';
is_deeply( [], $instructions->errors(), 'Checking no error returned.' );
is( ref($xml), 'HASH', "Instructions::convert returned hashref" );
is( keys %{ $xml },
  1, "Instructions::convert returned a hashref contain 1 key" );

my $xml_simple;
lives_ok { $xml_simple = XMLin( $xml->{ 9999 }, ForceArray => 1 ) }
'Verify results are valid XML';
is( $xml_simple->{ ID },   9999,                        'Checking ID' );
is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type },  'Checking Type' );
is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site' );
is( $xml_simple->{ Patient }->[0]->{ IBEX }->[0],
  $patient->ibex(), 'Checking Patient IBEX' );
is_deeply( valid_instructions(), $xml_simple->{ Data }->[0], 'Verifying <Data> was populated with XML');

sub blank_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  return $trigger_filename;
}

sub valid_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  while (<DATA>) {
    print $filehandler $_;
  }
  close($filehandler);

  return $trigger_filename;
}

sub valid_instructions {
  return {
    'Instructions' => [
      { 'Text' => [
          'PLEASE READ CAREFULLY',
          {},
          {},
          {},
          'You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.',
          {},
          {},
          {},
          'XRAYS',
          {},
          {},
          {},
          'The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.',
          {},
          {},
          {},
          'CULTURES',
          {},
          {},
          {},
          'Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.',
          {},
          {},
          'TREATED BY:',
          {},
          {},
          'MEDICAL INSTRUCTIONS',
          {},
          '  ALCOHOL AND DRUG ABUSE',
          '   Alcohol and Drug Use ',
          '   When Is It Abuse? When Is It Addiction?',
          {},
          '   When alcohol and/or drug use interferes with normal living activities, it is called alcohol and/or drug abuse. Problems can be with family and friends, one\'s job, health issues, legal issues, financial and emotional problems. Mood swings are not uncommon. Depression may even develop and persist.',
          {},
          '   When abuse continues even with bad consequences, the substance abuse may have progressed to addiction. Addiction to alcohol is usually referred to as alcoholism. Addiction to other substances is often referred to as drug addiction. Chemical dependency also describes the condition where a person cannot control their alcohol and/or drug use.',
          {},
          '   CAUSES ',
          '   The cause of alcoholism and drug addiction (chemical dependency) is unknown.',
          '   Research has found that having an alcoholic family member makes it more likely to have another family member become an alcoholic as well. ',
          '   A person\'s risk for developing alcoholism or drug addiction can increase based on the person\'s environment. This includes:',
          '   Where and how he or she lives.',
          '   Family, friends, and culture. ',
          '   	Peer pressure.',
          '   How easy it is to get alcohol and drugs.',
          {},
          {},
          '   SYMPTOMS',
          '   A strong need or instinct to drink and/or use drugs (cravings). ',
          '   Not able to limit drinking and/or drug-taking on any given occasion (loss of control). ',
          '   Withdrawal symptoms such as nausea, sweating, shakiness and anxiety occur when alcohol and/or drug use is stopped after a period of heavy drinking and/or using (physical dependence). ',
          '   The need to drink greater amounts of alcohol or take greater amounts of drugs in order to "get high" (tolerance). ',
          {},
          '   DIAGNOSIS',
          '   The diagnosis is best made by a physician who specializes in addiction medicine or a licensed drug and alcohol specialist. However, it is possible to get an idea if you have a problem by answering the questions below.',
          {},
          '   Have you been told by friends or family that drugs/alcohol has become a problem?',
          '   Do you get into fights when drinking or using drugs?				',
          '   Do you not remember what you do while using (blackouts)?',
          '   Do you lie about use or amounts of drugs or alcohol you consume?',
          '   Do you need chemicals to get you going?',
          '   Do you suffer in work performance or school because of drug or alcohol use?',
          '   Do you get sick from use of drugs or alcohol, but keep using anyway?',
          '   Do you need drugs or alcohol to relate to people or feel comfortable in social situations?',
          '   Do you use drugs or alcohol to forget problems?',
          {},
          '   If you answered yes to any of the above questions, you show signs of chemical dependency. Professional evaluation is suggested. The longer you use drugs and alcohol, the greater the problems will become.',
          {},
          '   TREATMENT',
          '   Alcoholism/addiction has little to do with willpower. Alcoholics and addicts have an uncontrollable need for alcohol and/or drugs that overrides their ability to stop drinking or using. This need can be as strong as the need for food or water. Although some people are able to recover from alcoholism/addiction without help, most alcoholics and addicts need help. With treatment and support, many people are able to stop drinking and using drugs. Long term recovery is possible. ',
          {},
          '   Addiction cannot be cured but it can be treated successfully. Most hospitals and clinics can refer you to a specialized care center. ',
          {},
          '   Document Released: 12/12/2002  Document Re-Released: 09/26/2009',
          "   ExitCare\x{ae} Patient Information \x{a9}2011 ExitCare, LLC.",
          {},
          '  DRUG ABUSE, FAQ\'S',
          '   Drug Abuse, ',
          '   Frequently Asked Questions, NIDA',
          {},
          '   Drug addiction is a complex brain disease. It is characterized by compulsive, at times uncontrollable, drug craving, seeking, and use that persists even in the face of extremely negative results. Drug seeking becomes compulsive, in large part as a result of the effects of prolonged drug use on brain functioning and, thus, on behavior. For many people, drug addiction becomes chronic, with relapses possible even after long periods of being off the drug.',
          {},
          '   HOW QUICKLY CAN I BECOME ADDICTED TO A DRUG?',
          '   There is no easy answer to this. If and how quickly you might become addicted to a drug depends on many factors including the biology of your body. All drugs are potentially harmful and may have life-threatening consequences associated with their use. There are also vast differences among individuals in sensitivity to various drugs. While one person may use a drug many times and suffer no ill effects, another person may be particularly vulnerable and overdose or developing a craving with the first use. There is no way of knowing in advance how someone may react.',
          {},
          '   HOW DO I KNOW IF SOMEONE IS ADDICTED TO DRUGS?',
          '   If a person is compulsively seeking and using a drug despite negative consequences (such as loss of job, debt, physical problems brought on by drug abuse, or family problems) then he or she is probably addicted. Those who screen for drug problems, such as physicians, have developed the CAGE questionnaire. These four simple questions can help detect substance abuse problems:',
          '   Have you ever felt you ought to Cut down on your drinking/drug use? ',
          '   Have people ever Annoyed you by criticizing your drinking/drug use? ',
          '   Have you ever felt bad or Guilty about your drinking/drug use? ',
          '   Have you ever had a drink or taken a drug first thing in the morning to steady your nerves or get rid of a hangover (Eye-opener)? ',
          {},
          '   WHAT ARE THE PHYSICAL SIGNS OF ABUSE OR ADDICTION?',
          '   The physical signs of abuse or addiction can vary depending on the person and the drug being abused. For example, someone who abuses marijuana may have a chronic cough or worsening of asthmatic conditions. THC, the chemical in marijuana responsible for producing its effects, is associated with weakening the immune system which makes the user more vulnerable to infections, such as pneumonia. Each drug has short-term and long-term physical effects. Stimulants like cocaine increase heart rate and blood pressure, whereas opioids like heroin may slow the heart rate and reduce breathing (respiration). ',
          {},
          '   ARE THERE EFFECTIVE TREATMENTS FOR DRUG ADDICTION?',
          '   Drug addiction can be effectively treated with behavioral-based therapies and, for addiction to some drugs such as heroin or nicotine, medications may be used. Treatment may vary for each person depending on the type of drug(s) being used and multiple courses of treatment may be needed to achieve success. Research has revealed 13 basic principles that underlie effective drug addiction treatment. These are discussed in NIDA\'s Principles of Drug Addiction Treatment: A Research-Based Guide.',
          {},
          '   WHERE CAN I FIND INFORMATION ABOUT DRUG TREATMENT PROGRAMS?',
          '   For referrals to treatment programs, visit the Substance Abuse and Mental Health Services Administration online at http://findtreatment.samhsa.gov/. ',
          '   NIDA publishes an expanding series of treatment manuals, the "clinical toolbox," that gives drug treatment providers research-based information for creating effective treatment programs.',
          {},
          '   WHAT IS DETOXIFICATION, OR "DETOX"?',
          '   Detoxification is the process of allowing the body to rid itself of a drug while managing the symptoms of withdrawal. It is often the first step in a drug treatment program and should be followed by treatment with a behavioral-based therapy and/or a medication, if available. Detox alone with no follow-up is not treatment. ',
          {},
          '   WHAT IS WITHDRAWAL? HOW LONG DOES IT LAST?',
          '   Withdrawal is the variety of symptoms that occur after use of some addictive drugs is reduced or stopped. Length of withdrawal and symptoms vary with the type of drug. For example, physical symptoms of heroin withdrawal may include restlessness, muscle and bone pain, insomnia, diarrhea, vomiting, and cold flashes. These physical symptoms may last for several days, but the general depression, or dysphoria (opposite of euphoria), that often accompanies heroin withdrawal, may last for weeks. In many cases withdrawal can be easily treated with medications to ease the symptoms. But treating withdrawal is not the same as treating addiction. ',
          {},
          '   WHAT ARE THE COSTS OF DRUG ABUSE TO SOCIETY?',
          '   Beyond the raw numbers are other costs to society:',
          '   Spread of infectious diseases such as HIV/AIDS and hepatitis C either through sharing of drug paraphernalia or unprotected sex. ',
          '   Deaths due to overdose or other complications from drug use. ',
          '   Effects on unborn children of pregnant drug users. ',
          '   Other effects such as crime and homelessness. ',
          {},
          '   IF A PREGNANT WOMAN ABUSES DRUGS, DOES IT AFFECT THE FETUS?',
          '   Many substances including alcohol, nicotine, and drugs of abuse can have negative effects on the developing fetus because they are transferred to the fetus across the placenta. For example, nicotine has been connected with premature birth and low birth weight, as has the use of cocaine. Scientific studies have shown that babies born to marijuana users were shorter, weighed less, and had smaller head sizes than those born to mothers who did not use the drug. Smaller babies are more likely to develop health problems. ',
          '   Whether a baby\'s health problems, if caused by a drug, will continue as the child grows, is not always known. Research does show that children born to mothers who used marijuana regularly during pregnancy may have trouble concentrating, when older. Our research continues to produce insights on the negative effects of drug use on the fetus.',
          {},
          '   HOW CAN I RECEIVE EDUCATIONAL MATERIALS REGARDING DRUG ABUSE?',
          '   NIDA produces a variety of educational materials for the general public and healthcare providers.',
          {},
          '   Information courtesy of NIDA (National Institute of Drug Abuse), part of the NIH (National Institute of Health)',
          {},
          '   Document Released: 12/20/2004  Document Re-Released: 04/05/2010',
          "   ExitCare\x{ae} Patient Information \x{a9}2011 ExitCare, LLC.",
          {},
          'NOTE:  The examination and treatment you have received in our Emergency Department has been rendered on an emergency basis, and is not intended to be a substitute for your primary care physician.  It is important that your doctor checks you again and that you report any new or remaining problems at that time.',
          {},
          'If you were given a prescription for a medication that you have not previously taken, please be aware that some drugs can cause drowsiness.  Please use caution when driving or operating machinery.',
          {},
          {},
          {},
          'If you had x-rays, an EKG, or lab tests today, they have been reviewed by your emergency physician. We will contact you at once if other important findings are noted after further review by other members of our medical staff.  If you do not continue to improve or your condition worsens, please call your doctor or return to the emergency department right away. ',
          {},
          {},
          {},
          'If you are following up with a physician who will need to review any X-rays or CT scans performed today, please stop by our radiology department on the second floor of our hospital [SPECIFIC HOSPITAL LOCATION] to pick up a complimentary CD of your radiology images, prior to the appointment.  Please allow 24 hours prior to picking them up and be aware that we can serve you more quickly during regular business hours.',
          {},
          {},
          {},
          'If you should become worse in any way do not hesitate to return to an Emergency Department immediately or call us at [ED PHONE NUMBER]',
          {},
          {},
          {},
          'I acknowledge receipt of these instructions. I understand that my condition may require more care and will arrange for further treatment as recommended.DISCHARGE INSTRUCTIONS RECEIPT',
          'As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can\'t reach your doctor, return to the emergency department.',
          {},
          {},
          'YOU WERE TREATED DURING YOUR VISIT BY:',
          {},
          {},
          'THE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN',
          '  ALCOHOL AND DRUG ABUSE',
          '  DRUG ABUSE, FAQ\'S',
          {},
          '____________________',
          {},
          {},
          '__________________________________________________________________________',
          {},
          'CONTACT YOUR PRIMARY CARE PHYSICIAN:',
          {},
          {},
          {},
          'Please contact your PCP as soon as possible and inform them of this Emergency Department visit.  Most insurance policies require this and you may be held responsible for your entire Emergency Department bill if you do not get your primary care physicians authorization for the ER visit.',
          {},
          {},
          {},
          'Also, before calling to see any specialist you may have been referred to, you should also contact your PCP.  Most insurance plans now require prior authorization from your PCP in order to be referred to any specialist, such as a surgeon or orthopedic surgeon.',
          {},
          '__________________________________________________________________________',
          {},
          'PROBLEMS AT FOLLOWUP:',
          {},
          {},
          {},
          'If you have any problems seeing the doctor for follow up appointment, please call us at 302-645-3554.',
          {},
          '__________________________________________________________________________',
          {},
          'ABILITY TO DRIVE TODAY:',
          {},
          {},
          {},
          'We feel that you (   )MAY (   ) MAY NOT   drive home today from the Department for a variety of reasons.  Talk with physician if you disagree.',
          {},
          '__________________________________________________________________________',
          {},
          'GENERAL INSTRIUCTIONS:',
          {},
          {},
          {},
          'Thanks for choosing Beebe Medical Center.  We hope you\'re satisfied with what the care you received.  Please call if there is any problem.',
          {},
          {},
          {},
          'This is to inform you that most insurance companies require you to notify them within 48 hours of seeking the emergency care.  Failure to do so may result in denial of payment for the services, thereby leaving you responsible for all costs incurred.  Call your PCP today.',
          {},
          {},
          {},
          'Any condition can change.  Some diseases worsen despite proper treatment.  Some problems began with unusual herb bake symptoms, and may require passage of time for sentence and findings to develop before the correct diagnosis can be made.  If you condition changes significantly, you should call or return for re-examination.',
          {},
          {},
          {},
          'All x-rays are interpreted by a radiologist.  This is usually done within 24 hours.  If there is an important difference between a radiologist\'s and your physician\'s reading of the x-rays, you will be notified.',
          {},
          {},
          {},
          'I understand, and have received a copy of, these instructions.',
          {},
          {},
          {},
          {},
          {},
          '_________________________________',
          {},
          'Patient (Or Representative)',
          {},
          {},
          {},
          {},
          {},
          {},
          {},
          '_________________________________',
          {},
          'Nurse (Witness)',
        ]
      }
    ]
  };

}
__DATA__
PLEASE READ CAREFULLY



You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.



XRAYS



The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.



CULTURES



Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.

(f3
(s1BTREATED BY:(s0B

(f3
(s1BMEDICAL INSTRUCTIONS(s0B

  (s1BALCOHOL AND DRUG ABUSE(s0B
   Alcohol and Drug Use 
   When Is It Abuse? When Is It Addiction?
   
   When alcohol and/or drug use interferes with normal living activities, it is called alcohol and/or drug abuse. Problems can be with family and friends, one's job, health issues, legal issues, financial and emotional problems. Mood swings are not uncommon. Depression may even develop and persist.
   
   When abuse continues even with bad consequences, the substance abuse may have progressed to addiction. Addiction to alcohol is usually referred to as alcoholism. Addiction to other substances is often referred to as drug addiction. Chemical dependency also describes the condition where a person cannot control their alcohol and/or drug use.
   
   CAUSES 
   The cause of alcoholism and drug addiction (chemical dependency) is unknown.
   Research has found that having an alcoholic family member makes it more likely to have another family member become an alcoholic as well. 
   A person's risk for developing alcoholism or drug addiction can increase based on the person's environment. This includes:
   Where and how he or she lives.
   Family, friends, and culture. 
   	Peer pressure.
   How easy it is to get alcohol and drugs.
   
   
   SYMPTOMS
   A strong need or instinct to drink and/or use drugs (cravings). 
   Not able to limit drinking and/or drug-taking on any given occasion (loss of control). 
   Withdrawal symptoms such as nausea, sweating, shakiness and anxiety occur when alcohol and/or drug use is stopped after a period of heavy drinking and/or using (physical dependence). 
   The need to drink greater amounts of alcohol or take greater amounts of drugs in order to "get high" (tolerance). 
   
   DIAGNOSIS
   The diagnosis is best made by a physician who specializes in addiction medicine or a licensed drug and alcohol specialist. However, it is possible to get an idea if you have a problem by answering the questions below.
   
   Have you been told by friends or family that drugs/alcohol has become a problem?
   Do you get into fights when drinking or using drugs?				
   Do you not remember what you do while using (blackouts)?
   Do you lie about use or amounts of drugs or alcohol you consume?
   Do you need chemicals to get you going?
   Do you suffer in work performance or school because of drug or alcohol use?
   Do you get sick from use of drugs or alcohol, but keep using anyway?
   Do you need drugs or alcohol to relate to people or feel comfortable in social situations?
   Do you use drugs or alcohol to forget problems?
   
   If you answered yes to any of the above questions, you show signs of chemical dependency. Professional evaluation is suggested. The longer you use drugs and alcohol, the greater the problems will become.
   
   TREATMENT
   Alcoholism/addiction has little to do with willpower. Alcoholics and addicts have an uncontrollable need for alcohol and/or drugs that overrides their ability to stop drinking or using. This need can be as strong as the need for food or water. Although some people are able to recover from alcoholism/addiction without help, most alcoholics and addicts need help. With treatment and support, many people are able to stop drinking and using drugs. Long term recovery is possible. 
   
   Addiction cannot be cured but it can be treated successfully. Most hospitals and clinics can refer you to a specialized care center. 
   
   Document Released: 12/12/2002  Document Re-Released: 09/26/2009
   ExitCare® Patient Information ©2011 ExitCare, LLC.
 
  (s1BDRUG ABUSE, FAQ'S(s0B
   Drug Abuse, 
   Frequently Asked Questions, NIDA
   
   Drug addiction is a complex brain disease. It is characterized by compulsive, at times uncontrollable, drug craving, seeking, and use that persists even in the face of extremely negative results. Drug seeking becomes compulsive, in large part as a result of the effects of prolonged drug use on brain functioning and, thus, on behavior. For many people, drug addiction becomes chronic, with relapses possible even after long periods of being off the drug.
   
   HOW QUICKLY CAN I BECOME ADDICTED TO A DRUG?
   There is no easy answer to this. If and how quickly you might become addicted to a drug depends on many factors including the biology of your body. All drugs are potentially harmful and may have life-threatening consequences associated with their use. There are also vast differences among individuals in sensitivity to various drugs. While one person may use a drug many times and suffer no ill effects, another person may be particularly vulnerable and overdose or developing a craving with the first use. There is no way of knowing in advance how someone may react.
   
   HOW DO I KNOW IF SOMEONE IS ADDICTED TO DRUGS?
   If a person is compulsively seeking and using a drug despite negative consequences (such as loss of job, debt, physical problems brought on by drug abuse, or family problems) then he or she is probably addicted. Those who screen for drug problems, such as physicians, have developed the CAGE questionnaire. These four simple questions can help detect substance abuse problems:
   Have you ever felt you ought to Cut down on your drinking/drug use? 
   Have people ever Annoyed you by criticizing your drinking/drug use? 
   Have you ever felt bad or Guilty about your drinking/drug use? 
   Have you ever had a drink or taken a drug first thing in the morning to steady your nerves or get rid of a hangover (Eye-opener)? 
   
   WHAT ARE THE PHYSICAL SIGNS OF ABUSE OR ADDICTION?
   The physical signs of abuse or addiction can vary depending on the person and the drug being abused. For example, someone who abuses marijuana may have a chronic cough or worsening of asthmatic conditions. THC, the chemical in marijuana responsible for producing its effects, is associated with weakening the immune system which makes the user more vulnerable to infections, such as pneumonia. Each drug has short-term and long-term physical effects. Stimulants like cocaine increase heart rate and blood pressure, whereas opioids like heroin may slow the heart rate and reduce breathing (respiration). 
   
   ARE THERE EFFECTIVE TREATMENTS FOR DRUG ADDICTION?
   Drug addiction can be effectively treated with behavioral-based therapies and, for addiction to some drugs such as heroin or nicotine, medications may be used. Treatment may vary for each person depending on the type of drug(s) being used and multiple courses of treatment may be needed to achieve success. Research has revealed 13 basic principles that underlie effective drug addiction treatment. These are discussed in NIDA's Principles of Drug Addiction Treatment: A Research-Based Guide.
   
   WHERE CAN I FIND INFORMATION ABOUT DRUG TREATMENT PROGRAMS?
   For referrals to treatment programs, visit the Substance Abuse and Mental Health Services Administration online at http://findtreatment.samhsa.gov/. 
   NIDA publishes an expanding series of treatment manuals, the "clinical toolbox," that gives drug treatment providers research-based information for creating effective treatment programs.
   
   WHAT IS DETOXIFICATION, OR "DETOX"?
   Detoxification is the process of allowing the body to rid itself of a drug while managing the symptoms of withdrawal. It is often the first step in a drug treatment program and should be followed by treatment with a behavioral-based therapy and/or a medication, if available. Detox alone with no follow-up is not treatment. 
   
   WHAT IS WITHDRAWAL? HOW LONG DOES IT LAST?
   Withdrawal is the variety of symptoms that occur after use of some addictive drugs is reduced or stopped. Length of withdrawal and symptoms vary with the type of drug. For example, physical symptoms of heroin withdrawal may include restlessness, muscle and bone pain, insomnia, diarrhea, vomiting, and cold flashes. These physical symptoms may last for several days, but the general depression, or dysphoria (opposite of euphoria), that often accompanies heroin withdrawal, may last for weeks. In many cases withdrawal can be easily treated with medications to ease the symptoms. But treating withdrawal is not the same as treating addiction. 
   
   WHAT ARE THE COSTS OF DRUG ABUSE TO SOCIETY?
   Beyond the raw numbers are other costs to society:
   Spread of infectious diseases such as HIV/AIDS and hepatitis C either through sharing of drug paraphernalia or unprotected sex. 
   Deaths due to overdose or other complications from drug use. 
   Effects on unborn children of pregnant drug users. 
   Other effects such as crime and homelessness. 
   
   IF A PREGNANT WOMAN ABUSES DRUGS, DOES IT AFFECT THE FETUS?
   Many substances including alcohol, nicotine, and drugs of abuse can have negative effects on the developing fetus because they are transferred to the fetus across the placenta. For example, nicotine has been connected with premature birth and low birth weight, as has the use of cocaine. Scientific studies have shown that babies born to marijuana users were shorter, weighed less, and had smaller head sizes than those born to mothers who did not use the drug. Smaller babies are more likely to develop health problems. 
   Whether a baby's health problems, if caused by a drug, will continue as the child grows, is not always known. Research does show that children born to mothers who used marijuana regularly during pregnancy may have trouble concentrating, when older. Our research continues to produce insights on the negative effects of drug use on the fetus.
   
   HOW CAN I RECEIVE EDUCATIONAL MATERIALS REGARDING DRUG ABUSE?
   NIDA produces a variety of educational materials for the general public and healthcare providers.
   
   Information courtesy of NIDA (National Institute of Drug Abuse), part of the NIH (National Institute of Health)
   
   Document Released: 12/20/2004  Document Re-Released: 04/05/2010
   ExitCare® Patient Information ©2011 ExitCare, LLC.
 
NOTE:  The examination and treatment you have received in our Emergency Department has been rendered on an emergency basis, and is not intended to be a substitute for your primary care physician.  It is important that your doctor checks you again and that you report any new or remaining problems at that time.

If you were given a prescription for a medication that you have not previously taken, please be aware that some drugs can cause drowsiness.  Please use caution when driving or operating machinery.



If you had x-rays, an EKG, or lab tests today, they have been reviewed by your emergency physician. We will contact you at once if other important findings are noted after further review by other members of our medical staff.  If you do not continue to improve or your condition worsens, please call your doctor or return to the emergency department right away. 



If you are following up with a physician who will need to review any X-rays or CT scans performed today, please stop by our radiology department on the second floor of our hospital [SPECIFIC HOSPITAL LOCATION] to pick up a complimentary CD of your radiology images, prior to the appointment.  Please allow 24 hours prior to picking them up and be aware that we can serve you more quickly during regular business hours.



If you should become worse in any way do not hesitate to return to an Emergency Department immediately or call us at [ED PHONE NUMBER]



I acknowledge receipt of these instructions. I understand that my condition may require more care and will arrange for further treatment as recommended.<NEWPAGE-DISCHARGE INSTRUCTIONS RECEIPT>
As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.

(f3
(s1BYOU WERE TREATED DURING YOUR VISIT BY:(s0B

(f3
(s1BTHE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN(s0B
  ALCOHOL AND DRUG ABUSE
  DRUG ABUSE, FAQ'S

____________________

(f35
__________________________________________________________________________

CONTACT YOUR PRIMARY CARE PHYSICIAN:



Please contact your PCP as soon as possible and inform them of this Emergency Department visit.  Most insurance policies require this and you may be held responsible for your entire Emergency Department bill if you do not get your primary care physicians authorization for the ER visit.



Also, before calling to see any specialist you may have been referred to, you should also contact your PCP.  Most insurance plans now require prior authorization from your PCP in order to be referred to any specialist, such as a surgeon or orthopedic surgeon.

__________________________________________________________________________

PROBLEMS AT FOLLOWUP:



If you have any problems seeing the doctor for follow up appointment, please call us at 302-645-3554.

__________________________________________________________________________

ABILITY TO DRIVE TODAY:



We feel that you (   )MAY (   ) MAY NOT   drive home today from the Department for a variety of reasons.  Talk with physician if you disagree.

__________________________________________________________________________

GENERAL INSTRIUCTIONS:



Thanks for choosing Beebe Medical Center.  We hope you're satisfied with what the care you received.  Please call if there is any problem.



This is to inform you that most insurance companies require you to notify them within 48 hours of seeking the emergency care.  Failure to do so may result in denial of payment for the services, thereby leaving you responsible for all costs incurred.  Call your PCP today.



Any condition can change.  Some diseases worsen despite proper treatment.  Some problems began with unusual herb bake symptoms, and may require passage of time for sentence and findings to develop before the correct diagnosis can be made.  If you condition changes significantly, you should call or return for re-examination.



All x-rays are interpreted by a radiologist.  This is usually done within 24 hours.  If there is an important difference between a radiologist's and your physician's reading of the x-rays, you will be notified.



I understand, and have received a copy of, these instructions.





_________________________________

Patient (Or Representative)







_________________________________

Nurse (Witness)
