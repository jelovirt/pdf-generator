<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:model="com.elovirta.typst.model"
                xmlns:text="com.elovirta.typst.text"
                xmlns:layout="com.elovirta.typst.layout"
                xmlns:visualize="com.elovirta.typst.visualize"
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

  <xsl:template name="cover-image" as="element(layout:place)?">
    <xsl:variable name="horizontal" select="string($cover/@background-position-horizontal)" as="xs:string"/>
    <xsl:variable name="vertical" select="string($cover/@background-position-vertical)" as="xs:string"/>
    <xsl:for-each select="t:image-path($cover/@background-image)">
      <layout:place>
        <code:argument>
          <op:add>
            <code:variable name="{(map{ 'center': 'horizon', 'bottom': 'bottom' }($vertical), 'top')[1]}"/>
            <code:variable name="{(map{ 'center': 'center', 'right': 'right' }($horizontal), 'left')[1]}"/>
          </op:add>
        </code:argument>
        <!-- By default, the background starts at the top left corner of the text area. -->
        <xsl:if test="$horizontal = ('', 'left')">
          <code:argument name="dx">
            <xsl:apply-templates select="$margins ?inside" mode="length"/>
          </code:argument>
        </xsl:if>
        <xsl:if test="$vertical = ('', 'top')">
          <code:argument name="dy">
            <xsl:apply-templates select="$margins ?top" mode="length"/>
          </code:argument>
        </xsl:if>
        <code:argument>
          <visualize:image>
            <code:argument><type:str>{.}</type:str></code:argument>
            <code:argument name="width">
              <xsl:apply-templates select="$cover/@background-size-width" mode="length"/>
            </code:argument>
            <code:argument name="height">
              <xsl:apply-templates select="$cover/@background-size-height" mode="length"/>
            </code:argument>
          </visualize:image>
        </code:argument>
      </layout:place>
    </xsl:for-each>
  </xsl:template>

  <xsl:template name="cover-title" as="element()">
    <xsl:variable name="title" as="element(model:title)">
      <model:title>
        <code:argument>
          <xsl:apply-templates select="$cover-title" mode="styled">
            <xsl:with-param name="expression" as="element()">
              <xsl:choose>
                <xsl:when test="exists($cover-title-content)">
                  <xsl:call-template name="content">
                    <xsl:with-param name="content" select="$cover-title-content"/>
                    <xsl:with-param name="fields" as="map(xs:string, element())">
                      <xsl:map>
                        <xsl:map-entry key="'title'">
                          <code:variable name="title"/>
                        </xsl:map-entry>
                      </xsl:map>
                    </xsl:with-param>
                  </xsl:call-template>
                </xsl:when>
                <xsl:otherwise>
                  <code:variable name="title"/>
                </xsl:otherwise>
              </xsl:choose>
            </xsl:with-param>
          </xsl:apply-templates>
        </code:argument>
      </model:title>
    </xsl:variable>
    <xsl:variable name="leading" select="t:leading($cover-title)" as="map(*)?"/>
    <!-- The leading is outside of the text, so it can't be relative to the size of the text. -->
    <xsl:variable name="size" as="map(*)"
                  select="(t:length-value($cover-title/@font-size)[empty(?em) and empty(.('%'))], map{ 'em': 1 })[1]"/>
    <xsl:choose>
      <xsl:when test="exists($leading)">
        <code:block>
          <code:set>
            <model:par>
              <code:argument name="leading">
                <xsl:apply-templates select="t:add(map:remove($leading, 'em'), t:scale($size, ($leading ?em, 0)[1]))"
                                     mode="length"/>
              </code:argument>
            </model:par>
          </code:set>
          <xsl:sequence select="$title"/>
        </code:block>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$title"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="title-page" as="element(code:group)?">
    <xsl:choose>
      <xsl:when test="$has-cover-styles">
        <code:group>
          <code:let name="title-page">
            <code:parameters>
              <code:parameter name="title">
                <type:content/>
              </code:parameter>
              <code:parameter name="subtitle">
                <type:none/>
              </code:parameter>
              <code:parameter name="authors">
                <type:array/>
              </code:parameter>
            </code:parameters>
            <layout:page break-items="true">
              <code:argument name="header">
                <type:none/>
              </code:argument>
              <code:argument name="footer">
                <type:none/>
              </code:argument>
              <code:argument name="numbering">
                <type:none/>
              </code:argument>
              <xsl:if test="$has-indent">
                <xsl:call-template name="page-margin">
                  <xsl:with-param name="with-indent" select="false()"/>
                </xsl:call-template>
              </xsl:if>
              <code:argument name="background">
                <xsl:call-template name="cover-image"/>
              </code:argument>
              <code:argument name="fill">
                <xsl:apply-templates select="$cover/@background-color" mode="color"/>
              </code:argument>
              <code:argument>
                <xsl:call-template name="cover-content"/>
              </code:argument>
            </layout:page>
          </code:let>
        </code:group>
      </xsl:when>
      <xsl:when test="$has-title-font">
        <xsl:sequence select="$default-title-page"/>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="cover-content" as="element(code:block)">
    <xsl:variable name="alignment" as="element(code:variable)*">
      <xsl:apply-templates select="$cover-title/@text-align, $cover/@text-align" mode="alignment"/>
      <code:variable name="center"/>
    </xsl:variable>
    <xsl:variable name="space-before" as="element()">
      <xsl:apply-templates select="$cover-title/@space-before" mode="length"/>
      <xsl:on-empty>
        <type:ratio>30%</type:ratio>
      </xsl:on-empty>
    </xsl:variable>
    <xsl:variable name="subtitle" as="element(style)">
      <style font-size="16pt">
        <xsl:sequence select="$cover-subtitle/@*"/>
      </style>
    </xsl:variable>
    <code:block>
      <xsl:if test="$has-title-font">
        <code:set>
          <text:text>
            <code:argument name="font">
              <code:variable name="title-font"/>
            </code:argument>
          </text:text>
        </code:set>
      </xsl:if>
      <code:set>
        <text:text>
          <xsl:apply-templates select="$cover" mode="text"/>
        </text:text>
      </code:set>
      <code:set>
        <layout:align>
          <code:argument>
            <xsl:sequence select="$alignment[1]"/>
          </code:argument>
        </layout:align>
      </code:set>
      <code:set>
        <text:text>
          <code:argument name="hyphenate">
            <type:bool>false</type:bool>
          </code:argument>
        </text:text>
      </code:set>
      <layout:v>
        <code:argument>
          <xsl:sequence select="$space-before"/>
        </code:argument>
      </layout:v>
      <xsl:call-template name="cover-title"/>
      <xsl:where-populated>
        <layout:v>
          <xsl:where-populated>
            <code:argument>
              <xsl:apply-templates select="$cover-title/@space-after" mode="length"/>
            </code:argument>
          </xsl:where-populated>
        </layout:v>
      </xsl:where-populated>
      <code:if>
        <code:test>
          <op:ne>
            <code:variable name="subtitle"/>
            <type:none/>
          </op:ne>
        </code:test>
        <code:then>
          <xsl:where-populated>
            <layout:v>
              <xsl:where-populated>
                <code:argument>
                  <xsl:apply-templates select="$cover-subtitle/@space-before" mode="length"/>
                </code:argument>
              </xsl:where-populated>
            </layout:v>
          </xsl:where-populated>
          <xsl:apply-templates select="$subtitle" mode="styled">
            <xsl:with-param name="expression" as="element()">
              <code:variable name="subtitle"/>
            </xsl:with-param>
          </xsl:apply-templates>
        </code:then>
      </code:if>
      <code:if>
        <code:test>
          <op:gt>
            <code:method name="len">
              <code:variable name="authors"/>
            </code:method>
            <type:int>0</type:int>
          </op:gt>
        </code:test>
        <code:then>
          <layout:v>
            <code:argument><type:length>2em</type:length></code:argument>
          </layout:v>
          <text:text>
            <code:argument name="size">
              <type:length>13pt</type:length>
            </code:argument>
            <code:argument>
              <code:method name="join">
                <code:variable name="authors"/>
                <code:argument><type:str>, </type:str></code:argument>
              </code:method>
            </code:argument>
          </text:text>
        </code:then>
      </code:if>
    </code:block>
  </xsl:template>

</xsl:stylesheet>
