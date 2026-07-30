<?xml version="1.0" encoding="utf-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:msxsl="urn:schemas-microsoft-com:xslt" exclude-result-prefixes="msxsl">
  <xsl:output method="html" indent="yes"/>
  <xsl:variable name="smallcase" select="'abcdefghijklmnopqrstuvwxyz'" />
  <xsl:variable name="uppercase" select="'ABCDEFGHIJKLMNOPQRSTUVWXYZ'" />
  <xsl:template match="/">
    <html>
      <head>
        <title>
          <xsl:value-of select="monograph/@name"/>
        </title>
        <script type="text/javascript" src="/javascript/utilities.js"></script>
        <link rel="stylesheet" type="text/css" href="/stylesheet/Monograph.css" media="all"/>
      </head>
      <body>
        <div class="monographheader">
          <xsl:value-of select="monograph/@name"/><br/>
          <xsl:value-of select="monograph/@route"/><br/>
          <xsl:value-of select="monograph/@form"/><br/>
          <xsl:if test="monograph/@str">

          </xsl:if>
          <xsl:value-of select="monograph/@str"/>
          <hr class="headerline"/>
        </div>
        <xsl:for-each select="monograph/groups/group">
          <p/>
          <span class="groupheader">
            <xsl:if test="not(@cond != '' or @route != '')">
              [Default]
            </xsl:if>
            <xsl:if test="@cond != ''">
              Condition: <xsl:value-of select="@cond"/>
              <br/>
            </xsl:if>
            <xsl:if test="@route != ''">
              Route: <xsl:value-of select="@route"/>
              <br/>
            </xsl:if>
          </span>
          <br/>
          <table class="tablestyle" border="1" cellspacing="0">
            <tr class="data_row2">
              <th class="tablecellheaderstyle">Type</th>
              <th class="tablecellheaderstyle">Age</th>
              <xsl:if test="records/record/gestage">
                <th class="tablecellheaderstyle">Gest Age<br/>(weeks)</th>
              </xsl:if>
              <xsl:if test="records/record/neoweight">
                <th class="tablecellheaderstyle">Neo Weight<br/>(grams)</th>
              </xsl:if>
              <xsl:if test="records/record/single_max_unit">
                <th class="tablecellheaderstyle">Single Dose</th>
              </xsl:if>
              <xsl:if test="records/record/single_nte_unit">
                <th class="tablecellheaderstyle">Max Single Dose</th>
              </xsl:if>
              <xsl:if test="records/record/daily_low_unit">
                <th class="tablecellheaderstyle">Daily Dose</th>
              </xsl:if>
              <xsl:if test="records/record/daily_max_unit">
                <th class="tablecellheaderstyle">Max Daily Dose</th>
              </xsl:if>
              <xsl:if test="records/record/freq_low">
                <th class="tablecellheaderstyle">Admins/Day</th>
              </xsl:if>
              <xsl:if test="records/record/duration_low">
                <th class="tablecellheaderstyle">Duration<br/>(days)</th>
              </xsl:if>
              <xsl:if test="records/record/duration_max">
                <th class="tablecellheaderstyle">Max Duration<br/>(days)</th>
              </xsl:if>
              <xsl:if test="records/record/life_max_unit">
                <th class="tablecellheaderstyle">Max Lifetime Dose</th>
              </xsl:if>
              <xsl:if test="records/record/renal_ind">
                <th class="tablecellheaderstyle">Renal</th>
              </xsl:if>
              <xsl:if test="records/record/hepatic_ind">
                <th class="tablecellheaderstyle">Hepatic</th>
              </xsl:if>
              <xsl:if test="records/record/half_life_unit">
                <th class="tablecellheaderstyle">Half-life</th>
              </xsl:if>
            </tr>
            <xsl:for-each select="records/record">
              <xsl:variable name="css-class">
                <xsl:choose>
                    <xsl:when test="position() mod 2 = 1">
                      <td class="odds">data_row0</td>
                    </xsl:when>
                    <xsl:otherwise>
                        <td class="even">data_row1</td>
                    </xsl:otherwise>
                </xsl:choose>
              </xsl:variable>
              <tr class="{$css-class}">
                <td class="tablecellstyle">
                  <xsl:value-of select="translate(dosetype,$uppercase,$smallcase)"/>
                </td>
                <td class="tablecellstyle">
                  <xsl:value-of select="age"/>
                </td>
                <xsl:if test="../../records/record/gestage">
                  <td class="tablecellstyle">
                    <xsl:value-of select="gestage"/>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/neoweight">
                  <td class="tablecellstyle">
                    <xsl:value-of select="neoweight"/>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/single_max_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="single_max_unit">
                      <xsl:value-of select='format-number(single_max,"0.######")'/>
                      <xsl:value-of select="translate(single_max_unit,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/single_nte_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="single_nte_unit">
                      <xsl:value-of select='format-number(single_nte,"0.######")'/>
                      <xsl:value-of select="translate(single_nte_unit,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/daily_low_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="daily_low_unit">
                      <xsl:value-of select='format-number(daily_low,"0.######")'/>
                      <xsl:if test="daily_low_unit != daily_high_unit">
                        <xsl:value-of select="translate(daily_low_unit,$uppercase,$smallcase)"/>
                      </xsl:if>
                      -
                      <xsl:value-of select='format-number(daily_high,"0.######")'/>
                      <xsl:value-of select="translate(daily_high_unit,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/daily_max_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="daily_max_unit">
                      <xsl:value-of select='format-number(daily_max,"0.######")'/>
                      <xsl:value-of select="translate(daily_max_unit,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/freq_low">
                  <td class="tablecellstyle">
                    <xsl:if test="freq_low">
                      <xsl:value-of select='format-number(freq_low,"0.###")'/>
                      -
                      <xsl:value-of select='format-number(freq_high,"0.###")'/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/duration_low">
                  <td class="tablecellstyle">
                    <xsl:if test="duration_low">
                      <xsl:value-of select='format-number(duration_low,"0.###")'/>
					              <xsl:if test="duration_high">
                        -
                        <xsl:value-of select='format-number(duration_high,"0.###")'/>
					              </xsl:if>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/duration_max">
                  <td class="tablecellstyle">
                    <xsl:if test="duration_max">
                      <xsl:value-of select='format-number(duration_max,"0.###")'/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/life_max_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="life_max_unit">
                      <xsl:value-of select='format-number(life_max,"0.######")'/>
                      <xsl:value-of select="translate(life_max_unit,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/renal_ind">
                  <td class="tablecellstyle">
                    <xsl:if test="renal_ind">
                      <xsl:value-of select="renal_ind"/>
                    </xsl:if>
                    <xsl:if test="crcl">
                    -
                    <xsl:value-of select="translate(crcl,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/hepatic_ind">
                  <td class="tablecellstyle">
                    <xsl:if test="hepatic_ind">
                      <xsl:value-of select="hepatic_ind"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/half_life_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="half_life_unit">
                      <xsl:value-of select='format-number(half_life_low,"0.###")'/>
                      <xsl:if test="half_life_high">
                        -
                        <xsl:value-of select='format-number(half_life_high,"0.###")'/>
                      </xsl:if>
                      <xsl:value-of select="translate(half_life_unit,$uppercase,$smallcase)"/>
                    </xsl:if>
                  </td>
                </xsl:if>
              </tr>
            </xsl:for-each>
            <tr class="entry_row">
              <td colspan="100">
                <input type="button" value="Close" onmousedown="btnMouseDown(this)" onclick="window.open('','_self');window.close();"></input>
              </td>
            </tr>
          </table>
          <p/>
        </xsl:for-each>
      </body>
    </html>
  </xsl:template>
</xsl:stylesheet>
