<?xml version="1.0" encoding="utf-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:msxsl="urn:schemas-microsoft-com:xslt" exclude-result-prefixes="msxsl">
  <xsl:output method="html" indent="yes"/>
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
          <xsl:value-of select="monograph/@name"/>
          <hr class="headerline"/>
        </div>
        <xsl:if test="monograph/life_comment">
          <p/>
          <div class="lifecomment">
            <xsl:value-of select="monograph/life_comment"/>
          </div>
        </xsl:if>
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
              <th class="tablecellheaderstyle">Age</th>
              <th class="tablecellheaderstyle">Weight</th>
              <xsl:if test="records/record/gender">
                <th class="tablecellheaderstyle">Gender</th>
              </xsl:if>
              <xsl:if test="records/record/freq">
                <th class="tablecellheaderstyle">Frequency</th>
              </xsl:if>
              <xsl:if test="records/record/single_unit">
                <th class="tablecellheaderstyle">Single Dose</th>
              </xsl:if>
              <xsl:if test="records/record/daily_unit">
                <th class="tablecellheaderstyle">Daily Dose</th>
              </xsl:if>
              <xsl:if test="records/record/rate_unit">
                <th class="tablecellheaderstyle">CI Rate</th>
              </xsl:if>
              <xsl:if test="records/record/script_unit">
                <th class="tablecellheaderstyle">Prescription Max Dose</th>
              </xsl:if>
              <xsl:if test="@records/record/script_time_unit">
                <th class="tablecellheaderstyle">Prescription Max Duration</th>
              </xsl:if>
              <xsl:if test="records/record/life_unit">
                <th class="tablecellheaderstyle">Lifetime Max Dose</th>
              </xsl:if>
              <xsl:if test="records/record/renal">
                <th class="tablecellheaderstyle">Renal Imp</th>
              </xsl:if>
              <xsl:if test="records/record/liver">
                <th class="tablecellheaderstyle">Hepatic Imp</th>
              </xsl:if>
              <xsl:if test="records/record/comment">
                <th class="tablecellheaderstyle">Comment</th>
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
                  <xsl:value-of select="age"/>
                </td>
                <td class="tablecellstyle">
                  <xsl:value-of select="weight"/>
                </td>
                <xsl:if test="../../records/record/gender">
                  <td class="tablecellstyle">
                    <xsl:value-of select="gender"/>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/freq">
                  <td class="tablecellstyle">
                    <xsl:value-of select="freq"/>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/single_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="single_unit">
                      <xsl:value-of select='format-number(single_low,"0.######")'/>
                      -
                      <xsl:value-of select='format-number(single_high,"0.######")'/>
                      <xsl:value-of select="single_unit"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/daily_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="daily_unit">
                      <xsl:value-of select='format-number(daily_low,"0.######")'/>
                      -
                      <xsl:value-of select='format-number(daily_high,"0.######")'/>
                      <xsl:value-of select="daily_unit"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/rate_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="rate_unit">
                      <xsl:value-of select='format-number(rate_low,"0.######")'/>
                      -
                      <xsl:value-of select='format-number(rate_high,"0.######")'/>
                      <xsl:value-of select="rate_unit"/>
                      /
                      <xsl:if test="rate_time != 1">
                        <xsl:value-of select='format-number(rate_time,"0.######")'/>
                      </xsl:if>
                      <xsl:value-of select="rate_time_unit"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/script_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="script_unit">
                      <xsl:value-of select='format-number(script_max,"0.######")'/>
                      <xsl:value-of select="script_unit"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/script_time_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="script_time_unit">
                      <xsl:value-of select='format-number(script_time,"0.######")'/>
                      <xsl:value-of select="script_time_unit"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/life_unit">
                  <td class="tablecellstyle">
                    <xsl:if test="life_unit">
                      <xsl:value-of select='format-number(life_max,"0.######")'/>
                      <xsl:value-of select="life_unit"/>
                    </xsl:if>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/renal">
                  <td class="tablecellstyle">
                    <xsl:value-of select="renal"/>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/liver">
                  <td class="tablecellstyle">
                    <xsl:value-of select="liver"/>
                  </td>
                </xsl:if>
                <xsl:if test="../../records/record/comment">
                  <td class="tablecellstyle">
                    <xsl:value-of select="comment"/>
                  </td>
                </xsl:if>
              </tr>
            </xsl:for-each>
            <tr class="entry_row">
              <td colspan="100">
                <input type="button" value="Close" onmousedown="btnMouseDown(this)" class="btn size_med Blank_mid_normal" onclick="window.open('','_self');window.close();"></input>
            </td>
          </tr>
          </table>
          <p/>
        </xsl:for-each>
      </body>
    </html>
  </xsl:template>
</xsl:stylesheet>
