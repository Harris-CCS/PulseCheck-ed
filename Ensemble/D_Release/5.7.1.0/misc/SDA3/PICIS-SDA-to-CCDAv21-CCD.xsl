<?xml version="1.0" encoding="UTF-8"?>
<!-- confidentialityCode tempplate is overriden based on the following PICIS requirements -->
<!-- patient consent is captured in PulseCheck application and it's value (Y/N) is passed in withdraw_consent element in patient xml payload -->
<!-- withdraw_consent must be mapped to SDA3 Container.AdditionalInfo property -->
<!-- the logic implemented in this xsl is to send Restricted/R confidentiality code if withdraw_consant is set to Y -->
<!-- otherwise send Normal/N confidentiality code -->
<xsl:stylesheet version="1.0" xmlns="urn:hl7-org:v3" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:sdtc="urn:hl7-org:sdtc" xmlns:isc="http://extension-functions.intersystems.com" xmlns:exsl="http://exslt.org/common" xmlns:set="http://exslt.org/sets" exclude-result-prefixes="isc xsi sdtc exsl set">
    <xsl:include href="CDA-Support-Files/Export/Section-Modules/CCDAv21/Goals.xsl"/>
    <xsl:include href="SDA-to-CCDAv21-CCD.xsl"/>
    
    <xsl:template mode="document-confidentialityCode" match="Container">
        <xsl:choose>
            <xsl:when test="AdditionalInfo/AdditionalInfoItem='Y'"><confidentialityCode code="R" codeSystem="2.16.840.1.113883.5.25" displayName="Restricted"/></xsl:when>
            <xsl:otherwise><confidentialityCode code="N" codeSystem="2.16.840.1.113883.5.25" displayName="Normal"/></xsl:otherwise>
        </xsl:choose>
    </xsl:template>
    
    <xsl:template match="Container" mode="ExportCustom-ClinicalDocument">
     <!-- Goals module -->
     <xsl:apply-templates select="." mode="sG-Goals"/>
   </xsl:template>
   
   	<!-- Override template from \CDA-Support-Files\Export\Entry-Modules\CCDAv21\Encounter.xsl to include Diagnoses in html layout -->
    <xsl:template match="Encounter" mode="eE-encounters-NarrativeDetail-diagnoses">
		<xsl:param name="encounterPosition"/>
		<xsl:param name="encounterNumber"/>
		<xsl:apply-templates select="key('diagnosesByEncounter',$encounterNumber)[string-length(Diagnosis/Description/text())]" mode="eE-encounters-NarrativeDetail-diagnosis">
			<xsl:with-param name="encounterPosition" select="$encounterPosition"/>
		</xsl:apply-templates>
		<!-- Loop over all the "outer" Diagnosis elements having a Description in their "inner" Diagnosis element
			   and display that Description -->
		<xsl:for-each select="key('diagnosesByEncounter',$encounterNumber)">	
			<xsl:if test="position()>1"><br/></xsl:if>
			<content ID="{concat($exportConfiguration/encounterDiagnoses/narrativeLinkPrefixes/diagnosisDescription/text(),$encounterPosition,'-',position())}">
				<xsl:value-of select="Diagnosis/Description"/>
			</content>
		</xsl:for-each>
    </xsl:template>
    
	<!-- Setting needed for inclusion of Diagnoses in Encounter section -->
    <xsl:variable name="documentPatientSetting">Ambulatory</xsl:variable>
	
	<!-- Override template from \CDA-Support-Files\Export\Section-Modules\CCDAv21\VitalSigns.xsl to include LOINC 3150-0 -->
	<xsl:template match="Observation" mode="sVS-vitalSigns-validVitalSign">		
	<xsl:variable name="dU" select="translate(ObservationCode/Description/text(), $lowerCase, $upperCase)"/>
    <xsl:variable name="loincVitalSignCodes">|9279-1|8867-4|2710-2|8480-6|8462-4|8310-5|8302-2|8306-3|8287-5|3141-9|39156-5|59408-5|29463-7|3150-0|</xsl:variable>

	<xsl:if test="contains($loincVitalSignCodes, concat('|', ObservationCode/Code/text(), '|'))
			  or contains($dU,'RESPIRATORY') or contains($dU,'RESP RATE') or contains($dU,'RESPIRATION') or contains($dU,'HEART RATE') or contains($dU,'PULSE') or contains($dU,'O2 SAT') or contains($dU,'O2SAT') or contains($dU,'SO2') or contains($dU,'SYSTOLIC') or contains($dU,'DIASTOLIC') or contains($dU, 'TEMP') or contains($dU,'CRANIUM') or contains($dU,'SKULL') or contains($dU,'HEAD') or contains($dU,'WEIGHT') or contains($dU,'HEIGHT') or contains($dU,'BMI') or contains($dU,'BODY MASS')">
		<xsl:value-of select="concat(ObservationCode/Code/text(), '|')"/>
	</xsl:if>
	<!-- Use the following line instead, when we decide to support BSA. -->
	<!--<xsl:if test="contains($loincVitalSignCodes, concat('|', ObservationCode/Code/text(), '|')) or contains($dU,'RESPIRATORY') or contains($dU,'RESP RATE') or contains($dU,'RESPIRATION') or contains($dU,'HEART RATE') or contains($dU,'PULSE') or contains($dU,'O2 SAT') or contains($dU,'O2SAT') or contains($dU,'SO2') or contains($dU,'SYSTOLIC') or contains($dU,'DIASTOLIC') or contains($dU, 'TEMP') or contains($dU,'CRANIUM') or contains($dU,'SKULL') or contains($dU,'HEAD') or contains($dU,'WEIGHT') or contains($dU,'HEIGHT') or contains($dU,'BMI') or contains($dU,'BODY MASS') or contains($dU,'BSA') or contains($dU,'BODY SURFACE')"><xsl:value-of select="concat(ObservationCode/Code/text(), '|')"/></xsl:if>-->
	</xsl:template>

    
</xsl:stylesheet>