<?xml version="1.0" encoding="UTF-8"?>
<!-- confidentialityCode tempplate is overriden based on the following PICIS requirements -->
<!-- patient consent is captured in PulseCheck application and it's value (Y/N) is passed in withdraw_consent element in patient xml payload -->
<!-- withdraw_consent must be mapped to SDA3 Container.AdditionalInfo property -->
<!-- the logic implemented in this xsl is to send Restricted/R confidentiality code if withdraw_consant is set to Y -->
<!-- otherwise send Normal/N confidentiality code -->
<xsl:stylesheet version="1.0" xmlns="urn:hl7-org:v3" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:sdtc="urn:hl7-org:sdtc" xmlns:isc="http://extension-functions.intersystems.com" xmlns:exsl="http://exslt.org/common" xmlns:set="http://exslt.org/sets" exclude-result-prefixes="isc xsi sdtc exsl set">
    <xsl:include href="SDA-to-CCDA-CCD.xsl"/>
    
    <xsl:template mode="document-confidentialityCode" match="Container">
        <xsl:choose>
            <xsl:when test="AdditionalInfo/AdditionalInfoItem='Y'"><confidentialityCode code="R" codeSystem="2.16.840.1.113883.5.25" displayName="Restricted"/></xsl:when>
            <xsl:otherwise><confidentialityCode code="N" codeSystem="2.16.840.1.113883.5.25" displayName="Normal"/></xsl:otherwise>
        </xsl:choose>
    </xsl:template>
</xsl:stylesheet>