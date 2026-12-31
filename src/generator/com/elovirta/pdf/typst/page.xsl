<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:std="http://com.elovirta.pdf/typst/std"
                xmlns:tpl="http://com.elovirta.pdf/typst/template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Page, headers and footers, and body text. -->

  <!-- Page -->

  <xsl:variable name="default-margin" select="map{ 'cm': 2.5 }" as="map(*)"/>
  <xsl:variable name="margins" as="map(xs:string, map(*))">
    <xsl:map>
      <xsl:for-each select="'top', 'bottom', 'inside', 'outside'">
        <xsl:map-entry key="." select="(t:length-value($theme('page-' || .)), $default-margin)[1]"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:variable>
  <xsl:variable name="is-two-sided" select="boolean($theme ?page-mirror-margins)" as="xs:boolean"/>
  <xsl:variable name="has-mirrored-margins" as="xs:boolean"
                select="$is-two-sided and not($has-indent) and not(deep-equal($margins ?inside, $margins ?outside))"/>
  <xsl:variable name="has-margins" as="xs:boolean"
                select="$has-indent or (map:keys($margins) ! ('page-' || .)) = map:keys($theme)"/>

  <xsl:variable name="paper-names" as="map(xs:string, xs:string)" select="map{
    '297mm 420mm': 'a3',
    '210mm 297mm': 'a4',
    '148mm 210mm': 'a5',
    '184.1mm 266.7mm': 'us-executive',
    '182mm 257mm': 'jis-b5',
    '8.5in 14in': 'us-legal',
    '8.5in 11in': 'us-letter'
    }"/>

  <xsl:template name="page-size" as="element(t:arg)*">
    <xsl:variable name="width" as="element(t:length)?">
      <xsl:apply-templates select="$theme ?page-width" mode="length"/>
    </xsl:variable>
    <xsl:variable name="height" as="element(t:length)?">
      <xsl:apply-templates select="$theme ?page-height" mode="length"/>
    </xsl:variable>
    <xsl:variable name="portrait" select="$paper-names($width || ' ' || $height)" as="xs:string?"/>
    <xsl:variable name="landscape" select="$paper-names($height || ' ' || $width)" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="exists(($portrait, $landscape))">
        <t:arg name="paper">
          <t:string>{($portrait, $landscape)[1]}</t:string>
        </t:arg>
        <xsl:if test="empty($portrait)">
          <t:arg name="flipped">
            <t:literal>true</t:literal>
          </t:arg>
        </xsl:if>
      </xsl:when>
      <xsl:otherwise>
        <t:arg name="width">
          <xsl:sequence select="$width"/>
        </t:arg>
        <t:arg name="height">
          <xsl:sequence select="$height"/>
        </t:arg>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="page-margin" as="element(t:arg)">
    <xsl:param name="with-indent" as="xs:boolean"/>
    <xsl:variable name="lengths" select="map:keys($margins) ! t:format-length($margins(.))" as="xs:string+"/>
    <t:arg name="margin">
      <xsl:choose>
        <xsl:when test="$has-mirrored-margins">
          <t:dictionary>
            <xsl:for-each select="'top', 'bottom', 'inside', 'outside'">
              <t:entry key="{.}">
                <t:length>{t:format-length($margins(.))}</t:length>
              </t:entry>
            </xsl:for-each>
          </t:dictionary>
        </xsl:when>
        <xsl:when test="not($with-indent) and count(distinct-values($lengths)) eq 1">
          <t:length>{$lengths[1]}</t:length>
        </xsl:when>
        <xsl:otherwise>
          <t:dictionary>
            <t:entry key="top">
              <t:length>{t:format-length($margins ?top)}</t:length>
            </t:entry>
            <t:entry key="bottom">
              <t:length>{t:format-length($margins ?bottom)}</t:length>
            </t:entry>
            <t:entry key="left">
              <op:add>
                <xsl:if test="not($with-indent and t:is-zero($margins ?inside))">
                  <t:length>{t:format-length($margins ?inside)}</t:length>
                </xsl:if>
                <xsl:if test="$with-indent">
                  <t:variable name="body-indent"/>
                </xsl:if>
              </op:add>
            </t:entry>
            <t:entry key="right">
              <t:length>{t:format-length($margins ?outside)}</t:length>
            </t:entry>
          </t:dictionary>
        </xsl:otherwise>
      </xsl:choose>
    </t:arg>
  </xsl:template>

  <!-- Properties that need the exact position of a header or a footer in the page margin. -->
  <xsl:variable name="position-properties" as="xs:string+"
                select="'start-indent', 'end-indent', 'padding-before', 'padding-after', 'padding-start', 'padding-end',
                        'padding', 'display-align'"/>

  <!-- Header or footer of odd or even pages. -->
  <xsl:template name="running-content" as="element()">
    <xsl:param name="area" as="xs:string"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:variable name="style" select="t:properties($area || '-' || $side)" as="element(style)"/>
    <xsl:variable name="content" select="$theme($area || '-' || $side || '-content')" as="array(*)?"/>
    <xsl:variable name="horizontal" as="element(t:variable)">
      <xsl:apply-templates select="$style/@text-align" mode="alignment"/>
      <xsl:on-empty>
        <t:variable name="{if ($area eq 'header') then 'end' else 'center'}"/>
      </xsl:on-empty>
    </xsl:variable>
    <xsl:variable name="aligned-text" as="element(std:align)">
      <std:align>
        <xsl:sequence select="$horizontal"/>
        <xsl:apply-templates select="$style" mode="styled">
          <xsl:with-param name="expression" as="element()">
            <xsl:choose>
              <xsl:when test="exists($content)">
                <xsl:call-template name="content">
                  <xsl:with-param name="content" select="$content"/>
                  <xsl:with-param name="fields" select="$running-fields"/>
                </xsl:call-template>
              </xsl:when>
              <xsl:otherwise>
                <t:variable name="{if ($area eq 'header') then 'fields.title' else 'fields.folio'}"/>
              </xsl:otherwise>
            </xsl:choose>
          </xsl:with-param>
        </xsl:apply-templates>
      </std:align>
    </xsl:variable>
    <xsl:variable name="box" as="element(t:arg)*">
      <xsl:apply-templates select="t:with-descender($style)" mode="box"/>
    </xsl:variable>
    <xsl:variable name="has-box" select="exists($box[@name = ('fill', 'stroke')][not(t:literal)])" as="xs:boolean"/>
    <xsl:choose>
      <xsl:when test="$style/@*/name() = $position-properties or $has-box">
        <xsl:variable name="is-mirrored" select="$has-mirrored-margins and $side eq 'even'" as="xs:boolean"/>
        <xsl:variable name="left-margin" as="map(*)"
                      select="t:add($margins(if ($is-mirrored) then 'outside' else 'inside'), $body-indent)"/>
        <xsl:variable name="right-margin" as="map(*)"
                      select="$margins(if ($is-mirrored) then 'inside' else 'outside')"/>
        <tpl:margin-block>
          <op:add>
            <t:variable name="{
              (map{ 'before': 'top', 'center': 'horizon', 'after': 'bottom' }(string($style/@display-align)),
               if (empty($style/(@padding-before | @padding-after | @padding))) then 'horizon'
               else if ($area eq 'header') then 'top'
               else 'bottom')[1]}"/>
            <xsl:sequence select="$horizontal"/>
          </op:add>
          <xsl:for-each select="t:length-value($style/@start-indent)">
            <t:arg name="left">
              <t:length>{t:format-length(t:subtract(., $left-margin))}</t:length>
            </t:arg>
          </xsl:for-each>
          <xsl:for-each select="t:length-value($style/@end-indent)">
            <t:arg name="right">
              <t:length>{t:format-length(t:subtract(., $right-margin))}</t:length>
            </t:arg>
          </xsl:for-each>
          <xsl:choose>
            <xsl:when test="$has-box">
              <std:block>
                <t:arg name="width">
                  <t:length>100%</t:length>
                </t:arg>
                <xsl:sequence select="$box, $aligned-text"/>
              </std:block>
            </xsl:when>
            <xsl:otherwise>
              <xsl:for-each select="t:padding($style, 'before')[not(t:is-zero(.))]">
                <t:arg name="top">
                  <t:length>{t:format-length(.)}</t:length>
                </t:arg>
              </xsl:for-each>
              <xsl:for-each select="t:padding($style, 'after')[not(t:is-zero(.))]">
                <t:arg name="bottom">
                  <t:length>{t:format-length(.)}</t:length>
                </t:arg>
              </xsl:for-each>
              <xsl:sequence select="$aligned-text/*[2]"/>
            </xsl:otherwise>
          </xsl:choose>
        </tpl:margin-block>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$aligned-text"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- Arguments of the page function for a header or a footer. -->
  <xsl:template name="running-area" as="element(t:arg)*">
    <xsl:param name="area" as="xs:string"/>
    <xsl:if test="some $key in map:keys($theme) satisfies matches($key, '^' || $area || '-(odd|even)-')">
      <xsl:variable name="odd" as="element()">
        <xsl:call-template name="running-content">
          <xsl:with-param name="area" select="$area"/>
          <xsl:with-param name="side" select="'odd'"/>
        </xsl:call-template>
      </xsl:variable>
      <xsl:variable name="even" as="element()?">
        <xsl:if test="$is-two-sided">
          <xsl:call-template name="running-content">
            <xsl:with-param name="area" select="$area"/>
            <xsl:with-param name="side" select="'even'"/>
          </xsl:call-template>
        </xsl:if>
      </xsl:variable>
      <xsl:if test="($odd, $even)/self::tpl:margin-block">
        <t:arg name="{if ($area eq 'header') then 'header-ascent' else 'footer-descent'}">
          <t:length>0pt</t:length>
        </t:arg>
      </xsl:if>
      <t:arg name="{$area}">
        <t:context>
          <t:code-block>
            <xsl:if test="($odd, $even)//t:variable[starts-with(@name, 'fields.')]">
              <t:let name="fields">
                <tpl:running-fields/>
              </t:let>
            </xsl:if>
            <xsl:choose>
              <xsl:when test="empty($even) or deep-equal($odd, $even)">
                <xsl:sequence select="$odd"/>
              </xsl:when>
              <xsl:otherwise>
                <t:if>
                  <t:test>
                    <std:calc.odd>
                      <t:method name="first">
                        <t:method name="get">
                          <std:counter>
                            <t:variable name="page"/>
                          </std:counter>
                        </t:method>
                      </t:method>
                    </std:calc.odd>
                  </t:test>
                  <t:then>
                    <xsl:sequence select="$odd"/>
                  </t:then>
                  <t:else>
                    <xsl:sequence select="$even"/>
                  </t:else>
                </t:if>
              </xsl:otherwise>
            </xsl:choose>
          </t:code-block>
        </t:context>
      </t:arg>
    </xsl:if>
  </xsl:template>

  <xsl:template name="page-rules" as="element(t:set)*">
    <xsl:if test="$is-two-sided and $has-indent and not(deep-equal($margins ?inside, $margins ?outside))">
      <xsl:message>Mirrored page margins are not supported when the body text has a start-indent</xsl:message>
    </xsl:if>
    <t:set>
      <std:page break="true">
        <xsl:call-template name="page-size"/>
        <xsl:if test="$has-margins">
          <xsl:call-template name="page-margin">
            <xsl:with-param name="with-indent" select="$has-indent"/>
          </xsl:call-template>
        </xsl:if>
        <xsl:for-each select="$theme ?body-column-count">
          <t:arg name="columns">
            <t:literal>{.}</t:literal>
          </t:arg>
        </xsl:for-each>
        <xsl:call-template name="running-area">
          <xsl:with-param name="area" select="'header'"/>
        </xsl:call-template>
        <xsl:call-template name="running-area">
          <xsl:with-param name="area" select="'footer'"/>
        </xsl:call-template>
      </std:page>
    </t:set>
    <t:set>
      <std:columns>
        <t:arg name="gutter">
          <xsl:apply-templates select="$theme ?column-gap" mode="length"/>
        </t:arg>
      </std:columns>
    </t:set>
  </xsl:template>

  <!-- Body text -->

  <xsl:template name="body-rules" as="element(t:set)*">
    <!-- Paragraphs have the same space before and after. -->
    <xsl:variable name="spaces" as="attribute()*"
                  select="($body/@space-after, $body/@space-before)[exists(t:length-value(.))]"/>
    <t:set>
      <std:text>
        <xsl:apply-templates select="$body" mode="text"/>
      </std:text>
    </t:set>
    <t:set>
      <std:par>
        <xsl:if test="exists(t:leading($body))">
          <t:arg name="leading">
            <t:variable name="leading"/>
          </t:arg>
        </xsl:if>
        <t:arg name="spacing">
          <xsl:apply-templates select="($spaces[not(t:is-zero(t:length-value(.)))], $spaces)[1]" mode="space"/>
        </t:arg>
        <xsl:for-each select="$body/@text-align">
          <t:arg name="justify">
            <t:literal>{. = 'justify'}</t:literal>
          </t:arg>
        </xsl:for-each>
        <xsl:for-each select="t:length-value($body/@text-indent)[not(t:is-zero(.))]">
          <t:arg name="first-line-indent">
            <t:dictionary>
              <t:entry key="amount">
                <t:length>{t:format-length(.)}</t:length>
              </t:entry>
              <t:entry key="all">
                <t:literal>true</t:literal>
              </t:entry>
            </t:dictionary>
          </t:arg>
        </xsl:for-each>
      </std:par>
    </t:set>
    <t:set>
      <std:align>
        <xsl:apply-templates select="$body/@text-align[. = ('center', 'end', 'right', 'outside')]" mode="alignment"/>
      </std:align>
    </t:set>
  </xsl:template>

</xsl:stylesheet>
