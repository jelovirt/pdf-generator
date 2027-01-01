<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:foundations="com.elovirta.typst.foundations"
                xmlns:model="com.elovirta.typst.model"
                xmlns:text="com.elovirta.typst.text"
                xmlns:layout="com.elovirta.typst.layout"
                xmlns:introspection="com.elovirta.typst.introspection"
                xmlns:tpl="com.elovirta.typst.template"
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

  <xsl:template name="page-size" as="element(code:argument)*">
    <xsl:variable name="width" as="element()?">
      <xsl:apply-templates select="$theme ?page-width" mode="length"/>
    </xsl:variable>
    <xsl:variable name="height" as="element()?">
      <xsl:apply-templates select="$theme ?page-height" mode="length"/>
    </xsl:variable>
    <xsl:variable name="portrait" select="$paper-names($width || ' ' || $height)" as="xs:string?"/>
    <xsl:variable name="landscape" select="$paper-names($height || ' ' || $width)" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="exists(($portrait, $landscape))">
        <code:argument name="paper">
          <type:str>{($portrait, $landscape)[1]}</type:str>
        </code:argument>
        <xsl:if test="empty($portrait)">
          <code:argument name="flipped">
            <type:bool>true</type:bool>
          </code:argument>
        </xsl:if>
      </xsl:when>
      <xsl:otherwise>
        <code:argument name="width">
          <xsl:sequence select="$width"/>
        </code:argument>
        <code:argument name="height">
          <xsl:sequence select="$height"/>
        </code:argument>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="page-margin" as="element(code:argument)">
    <xsl:param name="with-indent" as="xs:boolean"/>
    <xsl:variable name="lengths" as="element()+">
      <xsl:apply-templates select="map:keys($margins) ! $margins(.)" mode="length"/>
    </xsl:variable>
    <code:argument name="margin">
      <xsl:choose>
        <xsl:when test="$has-mirrored-margins">
          <type:dictionary>
            <xsl:for-each select="'top', 'bottom', 'inside', 'outside'">
              <type:pair key="{.}">
                <xsl:apply-templates select="$margins(.)" mode="length"/>
              </type:pair>
            </xsl:for-each>
          </type:dictionary>
        </xsl:when>
        <xsl:when test="not($with-indent) and count(distinct-values($lengths)) eq 1">
          <xsl:sequence select="$lengths[1]"/>
        </xsl:when>
        <xsl:otherwise>
          <type:dictionary>
            <type:pair key="top">
              <xsl:apply-templates select="$margins ?top" mode="length"/>
            </type:pair>
            <type:pair key="bottom">
              <xsl:apply-templates select="$margins ?bottom" mode="length"/>
            </type:pair>
            <type:pair key="left">
              <op:add>
                <xsl:if test="not($with-indent and t:is-zero($margins ?inside))">
                  <xsl:apply-templates select="$margins ?inside" mode="length"/>
                </xsl:if>
                <xsl:if test="$with-indent">
                  <code:variable name="body-indent"/>
                </xsl:if>
              </op:add>
            </type:pair>
            <type:pair key="right">
              <xsl:apply-templates select="$margins ?outside" mode="length"/>
            </type:pair>
          </type:dictionary>
        </xsl:otherwise>
      </xsl:choose>
    </code:argument>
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
    <xsl:variable name="horizontal" as="element(code:variable)">
      <xsl:apply-templates select="$style/@text-align" mode="alignment"/>
      <xsl:on-empty>
        <code:variable name="{if ($area eq 'header') then 'end' else 'center'}"/>
      </xsl:on-empty>
    </xsl:variable>
    <xsl:variable name="aligned-text" as="element(layout:align)">
      <layout:align>
        <code:argument>
          <xsl:sequence select="$horizontal"/>
        </code:argument>
        <code:argument>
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
                  <xsl:sequence select="$running-fields(if ($area eq 'header') then 'title' else 'folio')"/>
                </xsl:otherwise>
              </xsl:choose>
            </xsl:with-param>
          </xsl:apply-templates>
        </code:argument>
      </layout:align>
    </xsl:variable>
    <xsl:variable name="box" as="element(code:argument)*">
      <xsl:apply-templates select="t:with-descender($style)" mode="box"/>
    </xsl:variable>
    <xsl:variable name="has-box" select="exists($box[@name = ('fill', 'stroke')][not(type:none)])" as="xs:boolean"/>
    <xsl:choose>
      <xsl:when test="$style/@*/name() = $position-properties or $has-box">
        <xsl:variable name="is-mirrored" select="$has-mirrored-margins and $side eq 'even'" as="xs:boolean"/>
        <xsl:variable name="left-margin" as="map(*)"
                      select="t:add($margins(if ($is-mirrored) then 'outside' else 'inside'), $body-indent)"/>
        <xsl:variable name="right-margin" as="map(*)"
                      select="$margins(if ($is-mirrored) then 'inside' else 'outside')"/>
        <tpl:margin-block>
          <code:argument>
            <op:add>
              <code:variable name="{
                (map{ 'before': 'top', 'center': 'horizon', 'after': 'bottom' }(string($style/@display-align)),
                 if (empty($style/(@padding-before | @padding-after | @padding))) then 'horizon'
                 else if ($area eq 'header') then 'top'
                 else 'bottom')[1]}"/>
              <xsl:sequence select="$horizontal"/>
            </op:add>
          </code:argument>
          <xsl:for-each select="t:length-value($style/@start-indent)">
            <code:argument name="left">
              <xsl:apply-templates select="t:subtract(., $left-margin)" mode="length"/>
            </code:argument>
          </xsl:for-each>
          <xsl:for-each select="t:length-value($style/@end-indent)">
            <code:argument name="right">
              <xsl:apply-templates select="t:subtract(., $right-margin)" mode="length"/>
            </code:argument>
          </xsl:for-each>
          <xsl:choose>
            <xsl:when test="$has-box">
              <code:argument>
                <layout:block>
                  <code:argument name="width">
                    <type:ratio>100%</type:ratio>
                  </code:argument>
                  <xsl:sequence select="$box"/>
                  <code:argument>
                    <xsl:sequence select="$aligned-text"/>
                  </code:argument>
                </layout:block>
              </code:argument>
            </xsl:when>
            <xsl:otherwise>
              <xsl:for-each select="t:padding($style, 'before')[not(t:is-zero(.))]">
                <code:argument name="top">
                  <xsl:apply-templates select="." mode="length"/>
                </code:argument>
              </xsl:for-each>
              <xsl:for-each select="t:padding($style, 'after')[not(t:is-zero(.))]">
                <code:argument name="bottom">
                  <xsl:apply-templates select="." mode="length"/>
                </code:argument>
              </xsl:for-each>
              <xsl:sequence select="$aligned-text/code:argument[2]"/>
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
  <xsl:template name="running-area" as="element(code:argument)*">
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
        <code:argument name="{if ($area eq 'header') then 'header-ascent' else 'footer-descent'}">
          <type:length>0pt</type:length>
        </code:argument>
      </xsl:if>
      <code:argument name="{$area}">
        <code:context>
          <code:block>
            <xsl:if test="($odd, $even)//code:field/code:variable[@name = 'fields']">
              <code:let name="fields">
                <tpl:running-fields/>
              </code:let>
            </xsl:if>
            <xsl:choose>
              <xsl:when test="empty($even) or deep-equal($odd, $even)">
                <xsl:sequence select="$odd"/>
              </xsl:when>
              <xsl:otherwise>
                <code:if>
                  <code:test>
                    <foundations:calc.odd>
                      <code:argument>
                        <code:method name="first">
                          <code:method name="get">
                            <introspection:counter>
                              <code:argument><code:variable name="page"/></code:argument>
                            </introspection:counter>
                          </code:method>
                        </code:method>
                      </code:argument>
                    </foundations:calc.odd>
                  </code:test>
                  <code:then>
                    <xsl:sequence select="$odd"/>
                  </code:then>
                  <code:else>
                    <xsl:sequence select="$even"/>
                  </code:else>
                </code:if>
              </xsl:otherwise>
            </xsl:choose>
          </code:block>
        </code:context>
      </code:argument>
    </xsl:if>
  </xsl:template>

  <xsl:template name="page-rules" as="element(code:set)*">
    <xsl:if test="$is-two-sided and $has-indent and not(deep-equal($margins ?inside, $margins ?outside))">
      <xsl:message>Mirrored page margins are not supported when the body text has a start-indent</xsl:message>
    </xsl:if>
    <code:set>
      <layout:page break-items="true">
        <xsl:call-template name="page-size"/>
        <xsl:if test="$has-margins">
          <xsl:call-template name="page-margin">
            <xsl:with-param name="with-indent" select="$has-indent"/>
          </xsl:call-template>
        </xsl:if>
        <xsl:for-each select="$theme ?body-column-count">
          <code:argument name="columns">
            <type:int>{.}</type:int>
          </code:argument>
        </xsl:for-each>
        <xsl:call-template name="running-area">
          <xsl:with-param name="area" select="'header'"/>
        </xsl:call-template>
        <xsl:call-template name="running-area">
          <xsl:with-param name="area" select="'footer'"/>
        </xsl:call-template>
      </layout:page>
    </code:set>
    <code:set>
      <layout:columns>
        <code:argument name="gutter">
          <xsl:apply-templates select="$theme ?column-gap" mode="length"/>
        </code:argument>
      </layout:columns>
    </code:set>
  </xsl:template>

  <!-- Body text -->

  <xsl:template name="body-rules" as="element(code:set)*">
    <!-- Paragraphs have the same space before and after. -->
    <xsl:variable name="spaces" as="attribute()*"
                  select="($body/@space-after, $body/@space-before)[exists(t:length-value(.))]"/>
    <code:set>
      <text:text>
        <xsl:apply-templates select="$body" mode="text"/>
      </text:text>
    </code:set>
    <code:set>
      <model:par>
        <xsl:if test="exists(t:leading($body))">
          <code:argument name="leading">
            <code:variable name="leading"/>
          </code:argument>
        </xsl:if>
        <code:argument name="spacing">
          <xsl:apply-templates select="($spaces[not(t:is-zero(t:length-value(.)))], $spaces)[1]" mode="space"/>
        </code:argument>
        <xsl:for-each select="$body/@text-align">
          <code:argument name="justify">
            <type:bool>{. = 'justify'}</type:bool>
          </code:argument>
        </xsl:for-each>
        <xsl:for-each select="t:length-value($body/@text-indent)[not(t:is-zero(.))]">
          <code:argument name="first-line-indent">
            <type:dictionary>
              <type:pair key="amount">
                <xsl:apply-templates select="." mode="length"/>
              </type:pair>
              <type:pair key="all">
                <type:bool>true</type:bool>
              </type:pair>
            </type:dictionary>
          </code:argument>
        </xsl:for-each>
      </model:par>
    </code:set>
    <code:set>
      <layout:align>
        <code:argument>
          <xsl:apply-templates select="$body/@text-align[. = ('center', 'end', 'right', 'outside')]" mode="alignment"/>
        </code:argument>
      </layout:align>
    </code:set>
  </xsl:template>

</xsl:stylesheet>
