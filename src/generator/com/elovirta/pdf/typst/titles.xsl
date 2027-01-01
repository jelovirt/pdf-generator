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
                xmlns:tpl="com.elovirta.typst.template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Titles of topics and chapters. -->

  <xsl:variable name="topic-styles" as="xs:string+"
                select="(1 to 6) ! string-join((1 to .) ! 'topic', '-')"/>
  <xsl:variable name="chapter-kinds" select="'part', 'chapter', 'appendix'" as="xs:string+"/>
  <xsl:variable name="has-title-styles" as="xs:boolean"
                select="$has-indent or exists(($topic-styles, $chapter-kinds, 'index') ! t:style(.)/@*)"/>

  <!-- Entry of heading-styles: arguments for text, for the space around the title, and for the block. -->
  <xsl:template match="style" mode="title-style" as="element(type:dictionary)">
    <xsl:param name="is-outdented" select="true()" as="xs:boolean"/>
    <xsl:variable name="indent" as="map(*)?" select="(t:length-value(@start-indent), $t:zero[$is-outdented])[1]"/>
    <xsl:variable name="without-zero-padding" as="element(style)">
      <style>
        <xsl:sequence select="@*[not(starts-with(name(), 'padding') and t:parse-length(.) ! t:is-zero(.))]"/>
      </style>
    </xsl:variable>
    <xsl:variable name="box" as="element(code:argument)*">
      <xsl:apply-templates select="t:with-descender($without-zero-padding)" mode="box"/>
    </xsl:variable>
    <xsl:variable name="text" as="element(code:argument)*">
      <xsl:apply-templates select="." mode="text">
        <xsl:with-param name="parent-size" select="$body-size" tunnel="yes"/>
      </xsl:apply-templates>
    </xsl:variable>
    <xsl:variable name="spacing" as="element(code:argument)*">
      <xsl:apply-templates select="." mode="spacing"/>
    </xsl:variable>
    <xsl:variable name="style" as="element(type:dictionary)">
      <type:dictionary>
        <type:pair key="text">
          <xsl:where-populated>
            <type:dictionary>
              <xsl:apply-templates select="$text" mode="entry"/>
            </type:dictionary>
          </xsl:where-populated>
        </type:pair>
        <xsl:if test="exists(t:text-functions(.))">
          <type:pair key="draw">
            <code:function>
              <code:parameter name="it"/>
              <xsl:apply-templates select="." mode="drawn">
                <xsl:with-param name="expression" as="element()">
                  <code:variable name="it"/>
                </xsl:with-param>
              </xsl:apply-templates>
            </code:function>
          </type:pair>
        </xsl:if>
        <type:pair key="align">
          <xsl:apply-templates select="@text-align" mode="alignment"/>
        </type:pair>
        <type:pair key="space">
          <xsl:where-populated>
            <type:dictionary>
              <xsl:apply-templates select="$spacing" mode="entry"/>
            </type:dictionary>
          </xsl:where-populated>
        </type:pair>
        <type:pair key="block">
          <xsl:where-populated>
            <type:dictionary>
              <xsl:apply-templates select="$box[not(@name = 'stroke' and type:none)]" mode="entry"/>
            </type:dictionary>
          </xsl:where-populated>
        </type:pair>
        <xsl:for-each select="$indent ! t:subtract(., $body-indent)[not(t:is-zero(.))]">
          <type:pair key="indent">
            <xsl:apply-templates select="." mode="length"/>
          </type:pair>
        </xsl:for-each>
      </type:dictionary>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="simplify"/>
  </xsl:template>

  <!-- Add the space for letters below the baseline, which Typst doesn't have, before a border below the title. -->
  <xsl:function name="t:with-descender" as="element(style)">
    <xsl:param name="style" as="element(style)"/>
    <style>
      <xsl:sequence select="$style/@*"/>
      <xsl:if test="$style/@border-after-style[not(. = ('', 'none', 'hidden'))]">
        <xsl:attribute name="padding-after"
                       select="t:format-length(t:add((t:padding($style, 'after'), $t:zero)[1], map{ 'em': 0.3 }))"/>
      </xsl:if>
    </style>
  </xsl:function>

  <!--
    Style of topics at the first level. They often have no space before them, because they start a page in a map without
    chapters. Topics in a chapter don't.
  -->
  <xsl:variable name="first-topic-style" as="element(style)">
    <style>
      <xsl:sequence select="t:style('topic')/(@* except @space-before[t:parse-length(.) ! t:is-zero(.)])"/>
    </style>
  </xsl:variable>

  <!-- Array of styles by level, without the empty styles at the end. -->
  <xsl:template name="level-styles" as="element(type:array)">
    <xsl:param name="styles" as="element(type:dictionary)*"/>
    <type:array break-items="true">
      <xsl:sequence select="$styles[position() le max((0, index-of($styles ! exists(*), true())))]"/>
    </type:array>
  </xsl:template>

  <xsl:template name="title-styles" as="element(code:group)*">
    <xsl:if test="$has-title-styles">
      <code:group>
        <code:comment>Styles of titles. The styles of topics are by depth in the chapter.</code:comment>
        <code:let name="heading-styles">
          <type:dictionary break-items="true">
            <xsl:for-each select="$chapter-kinds, 'index'">
              <xsl:variable name="style" as="element(style)">
                <style>
                  <xsl:sequence select="t:style('topic')/@*, t:style(.)/@*"/>
                </style>
              </xsl:variable>
              <xsl:variable name="title-style" as="element(type:dictionary)">
                <xsl:apply-templates select="$style" mode="title-style"/>
              </xsl:variable>
              <type:pair key="{.}">
                <xsl:sequence select="$title-style[*]"/>
              </type:pair>
            </xsl:for-each>
            <type:pair key="topics">
              <xsl:call-template name="level-styles">
                <xsl:with-param name="styles" as="element(type:dictionary)+">
                  <xsl:apply-templates select="$first-topic-style, tail($topic-styles) ! t:style(.)" mode="topic-title-style"/>
                </xsl:with-param>
              </xsl:call-template>
            </type:pair>
          </type:dictionary>
        </code:let>
      </code:group>
      <xsl:sequence select="$title-functions"/>
    </xsl:if>
  </xsl:template>

  <!-- In the PDF plug-in, titles have the indentation of the text from the fourth level. -->
  <xsl:template match="style" mode="topic-title-style" as="element(type:dictionary)">
    <xsl:apply-templates select="." mode="title-style">
      <xsl:with-param name="is-outdented" select="position() le 3"/>
    </xsl:apply-templates>
  </xsl:template>

  <xsl:variable name="numbered-levels" as="xs:boolean*"
                select="if (exists($topic-styles ! $theme('style-' || . || '-title-numbering')))
                        then $topic-styles ! boolean($theme('style-' || . || '-title-numbering'))
                        else ()"/>
  <xsl:variable name="has-mixed-numbering" select="count(distinct-values($numbered-levels)) gt 1" as="xs:boolean"/>

  <xsl:template name="title-number" as="element(code:group)?">
    <xsl:if test="$has-mixed-numbering">
      <code:group>
        <code:comment>Numbers of topics, only for the levels that have true.</code:comment>
        <code:let name="title-number">
          <code:parameters>
            <code:parameter name="numbers" spread="true"/>
          </code:parameters>
          <code:block>
            <code:let name="number">
              <tpl:topic-number>
                <code:argument spread="true">
                  <code:variable name="numbers"/>
                </code:argument>
              </tpl:topic-number>
            </code:let>
            <code:let name="levels">
              <type:array>
                <xsl:for-each select="$numbered-levels">
                  <type:bool>{.}</type:bool>
                </xsl:for-each>
              </type:array>
            </code:let>
            <code:if inline="true">
              <code:test>
                <op:and>
                  <op:ne>
                    <code:variable name="number"/>
                    <type:none/>
                  </op:ne>
                  <code:method name="at">
                    <code:variable name="levels"/>
                    <code:argument>
                      <op:subtract>
                        <code:method name="len">
                          <code:method name="split">
                            <code:variable name="number"/>
                            <code:argument><type:str>.</type:str></code:argument>
                          </code:method>
                        </code:method>
                        <type:int>1</type:int>
                      </op:subtract>
                    </code:argument>
                    <code:argument name="default">
                      <type:bool>false</type:bool>
                    </code:argument>
                  </code:method>
                </op:and>
              </code:test>
              <code:then>
                <code:variable name="number"/>
              </code:then>
            </code:if>
          </code:block>
        </code:let>
      </code:group>
    </xsl:if>
  </xsl:template>

  <xsl:template name="title-rules" as="element()*">
    <xsl:if test="$has-title-font">
      <code:show>
        <code:selector>
          <code:variable name="heading"/>
        </code:selector>
        <code:set>
          <text:text>
            <code:argument name="font">
              <code:variable name="title-font"/>
            </code:argument>
          </text:text>
        </code:set>
      </code:show>
      <code:show>
        <code:selector>
          <code:field name="caption">
            <code:variable name="figure"/>
          </code:field>
        </code:selector>
        <code:set>
          <text:text>
            <code:argument name="font">
              <code:variable name="title-font"/>
            </code:argument>
          </text:text>
        </code:set>
      </code:show>
    </xsl:if>
    <xsl:if test="$numbered-levels = true()">
      <code:set>
        <model:heading>
          <code:argument name="numbering">
            <code:variable name="{if ($has-mixed-numbering) then 'title-number' else 'topic-number'}"/>
          </code:argument>
        </model:heading>
      </code:set>
    </xsl:if>
    <xsl:if test="$has-title-styles">
      <code:show>
        <code:selector>
          <code:method name="where">
            <code:variable name="heading"/>
            <code:argument name="outlined">
              <type:bool>true</type:bool>
            </code:argument>
          </code:method>
        </code:selector>
        <code:function>
          <code:parameter name="it"/>
          <tpl:styled-title>
            <code:argument>
              <tpl:heading-style>
                <code:argument><code:variable name="it"/></code:argument>
              </tpl:heading-style>
            </code:argument>
            <code:argument><code:variable name="it"/></code:argument>
          </tpl:styled-title>
        </code:function>
      </code:show>
    </xsl:if>
    <xsl:call-template name="labeled-blocks">
      <xsl:with-param name="names" select="'section-title', 'example-title'"/>
      <xsl:with-param name="parent-size" select="$body-size" tunnel="yes"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Function that puts the label of a chapter before its title, if title-numbering is set. -->
  <xsl:template name="chapter-label" as="element(code:function)?">
    <xsl:param name="numbered" as="element()"/>
    <xsl:param name="unnumbered" as="element()"/>
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="values" as="element(type:pair)+">
      <xsl:for-each select="$chapter-kinds">
        <xsl:variable name="numbering" select="$theme('style-' || . || '-title-numbering')" as="item()?"/>
        <type:pair key="{.}">
          <xsl:sequence select="if (empty($numbering)) then $default
                                else if (boolean($numbering)) then $numbered
                                else $unnumbered"/>
        </type:pair>
      </xsl:for-each>
    </xsl:variable>
    <xsl:if test="some $value in $values satisfies not(deep-equal($value/*, $default))">
      <code:function>
        <code:parameter name="it"/>
        <xsl:choose>
          <xsl:when test="every $value in $values satisfies deep-equal($value/*, $values[1]/*)">
            <xsl:sequence select="$values[1]/*"/>
          </xsl:when>
          <xsl:otherwise>
            <code:method name="at">
              <type:dictionary>
                <xsl:sequence select="$values"/>
              </type:dictionary>
              <code:argument>
                <code:field name="kind">
                  <code:variable name="it"/>
                </code:field>
              </code:argument>
            </code:method>
          </xsl:otherwise>
        </xsl:choose>
      </code:function>
    </xsl:if>
  </xsl:template>

</xsl:stylesheet>
