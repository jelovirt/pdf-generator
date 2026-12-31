<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:std="http://com.elovirta.pdf/typst/std"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Title page. -->

  <!-- Path of an image. The generator copies the images, and changes the references to relative paths. -->
  <xsl:function name="t:image-path" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="string($value)[. and . ne 'none'] ! replace(., '^url\([''&quot;]?(.*?)[''&quot;]?\)$', '$1')"/>
  </xsl:function>

  <xsl:variable name="cover" select="t:style('cover')" as="element(style)"/>
  <xsl:variable name="cover-title" select="t:style('cover-title')" as="element(style)"/>
  <xsl:variable name="cover-subtitle" select="t:style('cover-titlealt')" as="element(style)"/>
  <xsl:variable name="cover-title-content" select="$theme ?style-cover-title-content" as="array(*)?"/>
  <xsl:variable name="has-cover-styles" as="xs:boolean"
                select="exists(($cover, $cover-title, $cover-subtitle)/@*) or exists($cover-title-content)"/>

  <xsl:template name="cover-image" as="element(std:place)?">
    <xsl:variable name="horizontal" select="string($cover/@background-position-horizontal)" as="xs:string"/>
    <xsl:variable name="vertical" select="string($cover/@background-position-vertical)" as="xs:string"/>
    <xsl:for-each select="t:image-path($cover/@background-image)">
      <std:place>
        <op:add>
          <t:variable name="{(map{ 'center': 'horizon', 'bottom': 'bottom' }($vertical), 'top')[1]}"/>
          <t:variable name="{(map{ 'center': 'center', 'right': 'right' }($horizontal), 'left')[1]}"/>
        </op:add>
        <!-- By default, the background starts at the top left corner of the text area. -->
        <xsl:if test="$horizontal = ('', 'left')">
          <t:arg name="dx">
            <t:length>{t:format-length($margins ?inside)}</t:length>
          </t:arg>
        </xsl:if>
        <xsl:if test="$vertical = ('', 'top')">
          <t:arg name="dy">
            <t:length>{t:format-length($margins ?top)}</t:length>
          </t:arg>
        </xsl:if>
        <std:image>
          <t:string>{.}</t:string>
          <t:arg name="width">
            <xsl:apply-templates select="$cover/@background-size-width" mode="length"/>
          </t:arg>
          <t:arg name="height">
            <xsl:apply-templates select="$cover/@background-size-height" mode="length"/>
          </t:arg>
        </std:image>
      </std:place>
    </xsl:for-each>
  </xsl:template>

  <xsl:template name="cover-title" as="element()">
    <xsl:variable name="title" as="element(std:title)">
      <std:title>
        <xsl:apply-templates select="$cover-title" mode="styled">
          <xsl:with-param name="expression" as="element()">
            <xsl:choose>
              <xsl:when test="exists($cover-title-content)">
                <xsl:call-template name="content">
                  <xsl:with-param name="content" select="$cover-title-content"/>
                  <xsl:with-param name="fields" as="map(xs:string, element())">
                    <xsl:map>
                      <xsl:map-entry key="'title'">
                        <t:variable name="title"/>
                      </xsl:map-entry>
                    </xsl:map>
                  </xsl:with-param>
                </xsl:call-template>
              </xsl:when>
              <xsl:otherwise>
                <t:variable name="title"/>
              </xsl:otherwise>
            </xsl:choose>
          </xsl:with-param>
        </xsl:apply-templates>
      </std:title>
    </xsl:variable>
    <xsl:variable name="leading" select="t:leading($cover-title)" as="map(*)?"/>
    <!-- The leading is outside of the text, so it can't be relative to the size of the text. -->
    <xsl:variable name="size" as="map(*)"
                  select="(t:length-value($cover-title/@font-size)[empty(?em) and empty(.('%'))], map{ 'em': 1 })[1]"/>
    <xsl:choose>
      <xsl:when test="exists($leading)">
        <t:code-block>
          <t:set>
            <std:par>
              <t:arg name="leading">
                <t:length>{
                  t:format-length(t:add(map:remove($leading, 'em'), t:scale($size, ($leading ?em, 0)[1])))
                }</t:length>
              </t:arg>
            </std:par>
          </t:set>
          <xsl:sequence select="$title"/>
        </t:code-block>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$title"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="title-page" as="element(t:group)?">
    <xsl:choose>
      <xsl:when test="$has-cover-styles">
        <t:group>
          <t:let name="title-page">
            <t:params>
              <t:param name="title">
                <t:content/>
              </t:param>
              <t:param name="subtitle">
                <t:literal>none</t:literal>
              </t:param>
              <t:param name="authors">
                <t:array/>
              </t:param>
            </t:params>
            <std:page break="true">
              <t:arg name="header">
                <t:literal>none</t:literal>
              </t:arg>
              <t:arg name="footer">
                <t:literal>none</t:literal>
              </t:arg>
              <t:arg name="numbering">
                <t:literal>none</t:literal>
              </t:arg>
              <xsl:if test="$has-indent">
                <xsl:call-template name="page-margin">
                  <xsl:with-param name="with-indent" select="false()"/>
                </xsl:call-template>
              </xsl:if>
              <t:arg name="background">
                <xsl:call-template name="cover-image"/>
              </t:arg>
              <t:arg name="fill">
                <xsl:apply-templates select="$cover/@background-color" mode="color"/>
              </t:arg>
              <xsl:call-template name="cover-content"/>
            </std:page>
          </t:let>
        </t:group>
      </xsl:when>
      <xsl:when test="$has-title-font">
        <xsl:sequence select="$default-title-page"/>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="cover-content" as="element(t:code-block)">
    <xsl:variable name="alignment" as="element(t:variable)*">
      <xsl:apply-templates select="$cover-title/@text-align, $cover/@text-align" mode="alignment"/>
      <t:variable name="center"/>
    </xsl:variable>
    <xsl:variable name="space-before" as="element(t:length)">
      <xsl:apply-templates select="$cover-title/@space-before" mode="length"/>
      <xsl:on-empty>
        <t:length>30%</t:length>
      </xsl:on-empty>
    </xsl:variable>
    <xsl:variable name="subtitle" as="element(style)">
      <style font-size="16pt">
        <xsl:sequence select="$cover-subtitle/@*"/>
      </style>
    </xsl:variable>
    <t:code-block>
      <xsl:if test="$has-title-font">
        <t:set>
          <std:text>
            <t:arg name="font">
              <t:variable name="title-font"/>
            </t:arg>
          </std:text>
        </t:set>
      </xsl:if>
      <t:set>
        <std:text>
          <xsl:apply-templates select="$cover" mode="text"/>
        </std:text>
      </t:set>
      <t:set>
        <std:align>
          <xsl:sequence select="$alignment[1]"/>
        </std:align>
      </t:set>
      <t:set>
        <std:text>
          <t:arg name="hyphenate">
            <t:literal>false</t:literal>
          </t:arg>
        </std:text>
      </t:set>
      <std:v>
        <xsl:sequence select="$space-before"/>
      </std:v>
      <xsl:call-template name="cover-title"/>
      <xsl:where-populated>
        <std:v>
          <xsl:apply-templates select="$cover-title/@space-after" mode="length"/>
        </std:v>
      </xsl:where-populated>
      <t:if>
        <t:test>
          <op:ne>
            <t:variable name="subtitle"/>
            <t:literal>none</t:literal>
          </op:ne>
        </t:test>
        <t:then>
          <xsl:where-populated>
            <std:v>
              <xsl:apply-templates select="$cover-subtitle/@space-before" mode="length"/>
            </std:v>
          </xsl:where-populated>
          <xsl:apply-templates select="$subtitle" mode="styled">
            <xsl:with-param name="expression" as="element()">
              <t:variable name="subtitle"/>
            </xsl:with-param>
          </xsl:apply-templates>
        </t:then>
      </t:if>
      <t:if>
        <t:test>
          <op:gt>
            <t:method name="len">
              <t:variable name="authors"/>
            </t:method>
            <t:literal>0</t:literal>
          </op:gt>
        </t:test>
        <t:then>
          <std:v>
            <t:length>2em</t:length>
          </std:v>
          <std:text>
            <t:arg name="size">
              <t:length>13pt</t:length>
            </t:arg>
            <t:method name="join">
              <t:variable name="authors"/>
              <t:string>, </t:string>
            </t:method>
          </std:text>
        </t:then>
      </t:if>
    </t:code-block>
  </xsl:template>

</xsl:stylesheet>
