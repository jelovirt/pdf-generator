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

  <!-- Titles of topics and chapters. -->

  <xsl:variable name="topic-styles" as="xs:string+"
                select="(1 to 6) ! string-join((1 to .) ! 'topic', '-')"/>
  <xsl:variable name="chapter-kinds" select="'part', 'chapter', 'appendix'" as="xs:string+"/>
  <xsl:variable name="has-title-styles" as="xs:boolean"
                select="$has-indent or exists(($topic-styles, $chapter-kinds, 'index') ! t:style(.)/@*)"/>

  <!-- Entry of heading-styles: arguments for text, for the space around the title, and for the block. -->
  <xsl:template match="style" mode="title-style" as="element(t:dictionary)">
    <xsl:param name="is-outdented" select="true()" as="xs:boolean"/>
    <xsl:variable name="indent" as="map(*)?" select="(t:length-value(@start-indent), $t:zero[$is-outdented])[1]"/>
    <xsl:variable name="without-zero-padding" as="element(style)">
      <style>
        <xsl:sequence select="@*[not(starts-with(name(), 'padding') and t:parse-length(.) ! t:is-zero(.))]"/>
      </style>
    </xsl:variable>
    <xsl:variable name="box" as="element(t:arg)*">
      <xsl:apply-templates select="t:with-descender($without-zero-padding)" mode="box"/>
    </xsl:variable>
    <xsl:variable name="text" as="element(t:arg)*">
      <xsl:apply-templates select="." mode="text">
        <xsl:with-param name="parent-size" select="$body-size" tunnel="yes"/>
      </xsl:apply-templates>
    </xsl:variable>
    <xsl:variable name="spacing" as="element(t:arg)*">
      <xsl:apply-templates select="." mode="spacing"/>
    </xsl:variable>
    <xsl:variable name="style" as="element(t:dictionary)">
      <t:dictionary>
        <t:entry key="text">
          <xsl:where-populated>
            <t:dictionary>
              <xsl:apply-templates select="$text" mode="entry"/>
            </t:dictionary>
          </xsl:where-populated>
        </t:entry>
        <xsl:if test="exists(t:text-functions(.))">
          <t:entry key="draw">
            <t:function>
              <t:params>
                <t:param name="it"/>
              </t:params>
              <xsl:apply-templates select="." mode="drawn">
                <xsl:with-param name="expression" as="element()">
                  <t:variable name="it"/>
                </xsl:with-param>
              </xsl:apply-templates>
            </t:function>
          </t:entry>
        </xsl:if>
        <t:entry key="align">
          <xsl:apply-templates select="@text-align" mode="alignment"/>
        </t:entry>
        <t:entry key="space">
          <xsl:where-populated>
            <t:dictionary>
              <xsl:apply-templates select="$spacing" mode="entry"/>
            </t:dictionary>
          </xsl:where-populated>
        </t:entry>
        <t:entry key="block">
          <xsl:where-populated>
            <t:dictionary>
              <xsl:apply-templates select="$box[not(@name = 'stroke' and t:literal)]" mode="entry"/>
            </t:dictionary>
          </xsl:where-populated>
        </t:entry>
        <xsl:for-each select="$indent ! t:subtract(., $body-indent)[not(t:is-zero(.))]">
          <t:entry key="indent">
            <t:length>{t:format-length(.)}</t:length>
          </t:entry>
        </xsl:for-each>
      </t:dictionary>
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
  <xsl:template name="level-styles" as="element(t:array)">
    <xsl:param name="styles" as="element(t:dictionary)*"/>
    <t:array break="true">
      <xsl:sequence select="$styles[position() le max((0, index-of($styles ! exists(*), true())))]"/>
    </t:array>
  </xsl:template>

  <xsl:template name="title-styles" as="element(t:group)*">
    <xsl:if test="$has-title-styles">
      <t:group>
        <t:comment>Styles of titles. The styles of topics are by depth in the chapter.</t:comment>
        <t:let name="heading-styles">
          <t:dictionary break="true">
            <xsl:for-each select="$chapter-kinds, 'index'">
              <xsl:variable name="style" as="element(style)">
                <style>
                  <xsl:sequence select="t:style('topic')/@*, t:style(.)/@*"/>
                </style>
              </xsl:variable>
              <xsl:variable name="title-style" as="element(t:dictionary)">
                <xsl:apply-templates select="$style" mode="title-style"/>
              </xsl:variable>
              <t:entry key="{.}">
                <xsl:sequence select="$title-style[*]"/>
              </t:entry>
            </xsl:for-each>
            <t:entry key="topics">
              <xsl:call-template name="level-styles">
                <xsl:with-param name="styles" as="element(t:dictionary)+">
                  <xsl:apply-templates select="$first-topic-style, tail($topic-styles) ! t:style(.)" mode="topic-title-style"/>
                </xsl:with-param>
              </xsl:call-template>
            </t:entry>
          </t:dictionary>
        </t:let>
      </t:group>
      <xsl:sequence select="$title-functions"/>
    </xsl:if>
  </xsl:template>

  <!-- In the PDF plug-in, titles have the indentation of the text from the fourth level. -->
  <xsl:template match="style" mode="topic-title-style" as="element(t:dictionary)">
    <xsl:apply-templates select="." mode="title-style">
      <xsl:with-param name="is-outdented" select="position() le 3"/>
    </xsl:apply-templates>
  </xsl:template>

  <xsl:variable name="numbered-levels" as="xs:boolean*"
                select="if (exists($topic-styles ! $theme('style-' || . || '-title-numbering')))
                        then $topic-styles ! boolean($theme('style-' || . || '-title-numbering'))
                        else ()"/>
  <xsl:variable name="has-mixed-numbering" select="count(distinct-values($numbered-levels)) gt 1" as="xs:boolean"/>

  <xsl:template name="title-number" as="element(t:group)?">
    <xsl:if test="$has-mixed-numbering">
      <t:group>
        <t:comment>Numbers of topics, only for the levels that have true.</t:comment>
        <t:let name="title-number">
          <t:params>
            <t:param name="numbers" spread="true"/>
          </t:params>
          <t:code-block>
            <t:let name="number">
              <tpl:topic-number>
                <t:spread>
                  <t:variable name="numbers"/>
                </t:spread>
              </tpl:topic-number>
            </t:let>
            <t:let name="levels">
              <t:array>
                <xsl:for-each select="$numbered-levels">
                  <t:literal>{.}</t:literal>
                </xsl:for-each>
              </t:array>
            </t:let>
            <t:if inline="true">
              <t:test>
                <op:and>
                  <op:ne>
                    <t:variable name="number"/>
                    <t:literal>none</t:literal>
                  </op:ne>
                  <t:method name="at">
                    <t:variable name="levels"/>
                    <op:subtract>
                      <t:method name="len">
                        <t:method name="split">
                          <t:variable name="number"/>
                          <t:string>.</t:string>
                        </t:method>
                      </t:method>
                      <t:literal>1</t:literal>
                    </op:subtract>
                    <t:arg name="default">
                      <t:literal>false</t:literal>
                    </t:arg>
                  </t:method>
                </op:and>
              </t:test>
              <t:then>
                <t:variable name="number"/>
              </t:then>
            </t:if>
          </t:code-block>
        </t:let>
      </t:group>
    </xsl:if>
  </xsl:template>

  <xsl:template name="title-rules" as="element()*">
    <xsl:if test="$has-title-font">
      <t:show>
        <t:selector>
          <t:variable name="heading"/>
        </t:selector>
        <t:set>
          <std:text>
            <t:arg name="font">
              <t:variable name="title-font"/>
            </t:arg>
          </std:text>
        </t:set>
      </t:show>
      <t:show>
        <t:selector>
          <t:field name="caption">
            <t:variable name="figure"/>
          </t:field>
        </t:selector>
        <t:set>
          <std:text>
            <t:arg name="font">
              <t:variable name="title-font"/>
            </t:arg>
          </std:text>
        </t:set>
      </t:show>
    </xsl:if>
    <xsl:if test="$numbered-levels = true()">
      <t:set>
        <std:heading>
          <t:arg name="numbering">
            <t:variable name="{if ($has-mixed-numbering) then 'title-number' else 'topic-number'}"/>
          </t:arg>
        </std:heading>
      </t:set>
    </xsl:if>
    <xsl:if test="$has-title-styles">
      <t:show>
        <t:selector>
          <std:heading method="where">
            <t:arg name="outlined">
              <t:literal>true</t:literal>
            </t:arg>
          </std:heading>
        </t:selector>
        <t:function>
          <t:params>
            <t:param name="it"/>
          </t:params>
          <tpl:styled-title>
            <tpl:heading-style>
              <t:variable name="it"/>
            </tpl:heading-style>
            <t:variable name="it"/>
          </tpl:styled-title>
        </t:function>
      </t:show>
    </xsl:if>
    <xsl:call-template name="labeled-blocks">
      <xsl:with-param name="names" select="'section-title', 'example-title'"/>
      <xsl:with-param name="parent-size" select="$body-size" tunnel="yes"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Function that puts the label of a chapter before its title, if title-numbering is set. -->
  <xsl:template name="chapter-label" as="element(t:function)?">
    <xsl:param name="numbered" as="element()"/>
    <xsl:param name="unnumbered" as="element()"/>
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="values" as="element(t:entry)+">
      <xsl:for-each select="$chapter-kinds">
        <xsl:variable name="numbering" select="$theme('style-' || . || '-title-numbering')" as="item()?"/>
        <t:entry key="{.}">
          <xsl:sequence select="if (empty($numbering)) then $default
                                else if (boolean($numbering)) then $numbered
                                else $unnumbered"/>
        </t:entry>
      </xsl:for-each>
    </xsl:variable>
    <xsl:if test="some $value in $values satisfies not(deep-equal($value/*, $default))">
      <t:function>
        <t:params>
          <t:param name="it"/>
        </t:params>
        <xsl:choose>
          <xsl:when test="every $value in $values satisfies deep-equal($value/*, $values[1]/*)">
            <xsl:sequence select="$values[1]/*"/>
          </xsl:when>
          <xsl:otherwise>
            <t:method name="at">
              <t:dictionary>
                <xsl:sequence select="$values"/>
              </t:dictionary>
              <t:field name="kind">
                <t:variable name="it"/>
              </t:field>
            </t:method>
          </xsl:otherwise>
        </xsl:choose>
      </t:function>
    </xsl:if>
  </xsl:template>

</xsl:stylesheet>
