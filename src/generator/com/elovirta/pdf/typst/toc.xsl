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

  <!-- Table of contents, and lists of topics in chapters. -->

  <!-- Dictionary of the styles of entries, for the toc-entry function. -->
  <xsl:template name="toc-style-dictionary" as="element(t:dictionary)">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:variable name="topics" as="element(t:array)">
      <xsl:call-template name="level-styles">
        <xsl:with-param name="styles" as="element(t:dictionary)+">
          <xsl:apply-templates select="(1 to 6) ! t:style($prefix || '-' || .)" mode="toc-style"/>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:variable>
    <t:dictionary break="true">
      <xsl:for-each select="$chapter-kinds[exists(t:style($prefix || '-' || .)/@*)]">
        <t:entry key="{.}">
          <xsl:apply-templates select="t:style($prefix || '-' || .)" mode="toc-style"/>
        </t:entry>
      </xsl:for-each>
      <xsl:if test="exists($topics/*)">
        <t:entry key="topics">
          <xsl:sequence select="$topics"/>
        </t:entry>
      </xsl:if>
    </t:dictionary>
  </xsl:template>

  <xsl:template match="style" mode="toc-style" as="element(t:dictionary)">
    <xsl:variable name="text" as="element(t:arg)*">
      <xsl:apply-templates select="." mode="text"/>
    </xsl:variable>
    <xsl:variable name="spacing-style" as="element(style)">
      <style>
        <xsl:if test="@space-before">
          <xsl:attribute name="space-after" select="'0pt'"/>
        </xsl:if>
        <xsl:sequence select="@space-before, @space-after"/>
      </style>
    </xsl:variable>
    <xsl:variable name="spacing" as="element(t:arg)*">
      <xsl:apply-templates select="$spacing-style" mode="spacing"/>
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
        <t:entry key="block">
          <xsl:where-populated>
            <t:dictionary>
              <xsl:apply-templates select="$spacing" mode="entry"/>
              <xsl:if test="@keep-with-next = 'always'">
                <t:entry key="sticky">
                  <t:literal>true</t:literal>
                </t:entry>
              </xsl:if>
            </t:dictionary>
          </xsl:where-populated>
        </t:entry>
        <xsl:for-each select="t:length-value(@start-indent) ! t:subtract(., $body-indent)[not(t:is-zero(.))]">
          <t:entry key="indent">
            <t:length>{t:format-length(.)}</t:length>
          </t:entry>
        </xsl:for-each>
      </t:dictionary>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="simplify"/>
  </xsl:template>

  <xsl:variable name="toc-styles" as="element(t:dictionary)">
    <xsl:call-template name="toc-style-dictionary">
      <xsl:with-param name="prefix" select="'toc'"/>
    </xsl:call-template>
  </xsl:variable>
  <xsl:variable name="has-toc-styles" select="exists($toc-styles/*)" as="xs:boolean"/>

  <!-- Kinds of chapters that start with a table of contents, and the styles of its entries. -->
  <xsl:variable name="layout-kinds" as="xs:string*"
                select="$chapter-kinds[$theme(. || '-layout') = 'MINITOC']
                                      [not($theme('style-' || . || '-toc') = false())]"/>
  <xsl:variable name="layout-styles" as="element(t:entry)*">
    <xsl:for-each select="$layout-kinds">
      <t:entry key="{.}">
        <xsl:call-template name="toc-style-dictionary">
          <xsl:with-param name="prefix" select=". || '-toc'"/>
        </xsl:call-template>
      </t:entry>
    </xsl:for-each>
  </xsl:variable>
  <xsl:variable name="has-layout-styles" select="exists($layout-styles/t:dictionary/*)" as="xs:boolean"/>

  <xsl:template name="toc-styles" as="element(t:group)*">
    <xsl:if test="$has-toc-styles or $has-layout-styles">
      <xsl:sequence select="$toc-entry-function"/>
    </xsl:if>
    <xsl:if test="$has-toc-styles">
      <t:group>
        <t:let name="toc-styles">
          <xsl:sequence select="$toc-styles"/>
        </t:let>
      </t:group>
    </xsl:if>
  </xsl:template>

  <xsl:template name="toc-rules" as="element()*">
    <xsl:variable name="title-style" as="element(t:dictionary)">
      <xsl:apply-templates select="$first-topic-style" mode="title-style"/>
    </xsl:variable>
    <xsl:variable name="has-toc-title-style" select="$has-title-styles and exists($title-style/*)" as="xs:boolean"/>
    <t:set>
      <std:outline>
        <xsl:for-each select="$theme ?style-toc-maximum-level">
          <t:arg name="depth">
            <t:literal>{.}</t:literal>
          </t:arg>
        </xsl:for-each>
        <xsl:if test="$has-toc-styles or $has-layout-styles">
          <t:arg name="indent">
            <t:length>0pt</t:length>
          </t:arg>
        </xsl:if>
      </std:outline>
    </t:set>
    <xsl:if test="$has-toc-styles or $has-toc-title-style">
      <t:show>
        <t:selector>
          <t:variable name="outline"/>
        </t:selector>
        <t:function>
          <t:params>
            <t:param name="it"/>
          </t:params>
          <t:code-block>
            <t:comment>Lists of topics in a chapter have no title, and their own style</t:comment>
            <t:if inline="true">
              <t:test>
                <op:eq>
                  <t:field name="title">
                    <t:variable name="it"/>
                  </t:field>
                  <t:literal>none</t:literal>
                </op:eq>
              </t:test>
              <t:then>
                <t:return>
                  <t:variable name="it"/>
                </t:return>
              </t:then>
            </t:if>
            <xsl:if test="$has-toc-styles">
              <t:show>
                <t:selector>
                  <t:field name="entry">
                    <t:variable name="outline"/>
                  </t:field>
                </t:selector>
                <tpl:toc-entry method="with">
                  <t:variable name="toc-styles"/>
                </tpl:toc-entry>
              </t:show>
            </xsl:if>
            <xsl:if test="$has-toc-title-style">
              <t:show>
                <t:selector>
                  <t:variable name="heading"/>
                </t:selector>
                <tpl:styled-title method="with">
                  <xsl:sequence select="$title-style"/>
                </tpl:styled-title>
              </t:show>
            </xsl:if>
            <t:variable name="it"/>
          </t:code-block>
        </t:function>
      </t:show>
    </xsl:if>
  </xsl:template>

  <xsl:template name="chapter-introduction" as="element(t:group)*">
    <xsl:if test="$has-layout-styles">
      <t:group>
        <t:let name="chapter-toc-styles">
          <t:dictionary break="true">
            <xsl:sequence select="$layout-styles"/>
          </t:dictionary>
        </t:let>
      </t:group>
    </xsl:if>
    <xsl:if test="exists($layout-kinds)">
      <t:group>
        <t:let name="chapter-introduction">
          <t:params>
            <t:param name="kind">
              <t:string>chapter</t:string>
            </t:param>
            <t:param name="body"/>
          </t:params>
          <t:code-block>
            <t:variable name="body"/>
            <t:let name="depths">
              <t:dictionary>
                <xsl:for-each select="$layout-kinds">
                  <xsl:variable name="maximum" as="xs:integer"
                                select="($theme('style-' || . || '-toc-maximum-level') ! xs:integer(.), 5)[1]"/>
                  <t:entry key="{.}">
                    <t:literal>{min(($maximum + 1, 6))}</t:literal>
                  </t:entry>
                </xsl:for-each>
              </t:dictionary>
            </t:let>
            <t:if>
              <t:test>
                <op:in>
                  <t:variable name="kind"/>
                  <t:variable name="depths"/>
                </op:in>
              </t:test>
              <t:then>
                <xsl:if test="$has-layout-styles">
                  <t:show>
                    <t:selector>
                      <t:field name="entry">
                        <t:variable name="outline"/>
                      </t:field>
                    </t:selector>
                    <tpl:toc-entry method="with">
                      <t:method name="at">
                        <t:variable name="chapter-toc-styles"/>
                        <t:variable name="kind"/>
                      </t:method>
                    </tpl:toc-entry>
                  </t:show>
                </xsl:if>
                <std:block>
                  <t:arg name="above">
                    <op:add>
                      <t:length>1em</t:length>
                      <t:variable name="leading"/>
                    </op:add>
                  </t:arg>
                  <t:arg name="below">
                    <op:add>
                      <t:length>1em</t:length>
                      <t:variable name="leading"/>
                    </op:add>
                  </t:arg>
                  <tpl:topics-in-chapter>
                    <t:arg name="title">
                      <t:literal>none</t:literal>
                    </t:arg>
                    <t:arg name="depth">
                      <t:method name="at">
                        <t:variable name="depths"/>
                        <t:variable name="kind"/>
                      </t:method>
                    </t:arg>
                  </tpl:topics-in-chapter>
                </std:block>
              </t:then>
            </t:if>
          </t:code-block>
        </t:let>
      </t:group>
    </xsl:if>
  </xsl:template>

</xsl:stylesheet>
