<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:model="com.elovirta.typst.model"
                xmlns:layout="com.elovirta.typst.layout"
                xmlns:tpl="com.elovirta.typst.template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Table of contents, and lists of topics in chapters. -->

  <!-- Dictionary of the styles of entries, for the toc-entry function. -->
  <xsl:template name="toc-style-dictionary" as="element(type:dictionary)">
    <xsl:param name="prefix" as="xs:string"/>
    <xsl:variable name="topics" as="element(type:array)">
      <xsl:call-template name="level-styles">
        <xsl:with-param name="styles" as="element(type:dictionary)+">
          <xsl:apply-templates select="(1 to 6) ! t:style($prefix || '-' || .)" mode="toc-style"/>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:variable>
    <type:dictionary break-items="true">
      <xsl:for-each select="$chapter-kinds[exists(t:style($prefix || '-' || .)/@*)]">
        <type:pair key="{.}">
          <xsl:apply-templates select="t:style($prefix || '-' || .)" mode="toc-style"/>
        </type:pair>
      </xsl:for-each>
      <xsl:if test="exists($topics/*)">
        <type:pair key="topics">
          <xsl:sequence select="$topics"/>
        </type:pair>
      </xsl:if>
    </type:dictionary>
  </xsl:template>

  <xsl:template match="style" mode="toc-style" as="element(type:dictionary)">
    <xsl:variable name="text" as="element(code:argument)*">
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
    <xsl:variable name="spacing" as="element(code:argument)*">
      <xsl:apply-templates select="$spacing-style" mode="spacing"/>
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
        <type:pair key="block">
          <xsl:where-populated>
            <type:dictionary>
              <xsl:apply-templates select="$spacing" mode="entry"/>
              <xsl:if test="@keep-with-next = 'always'">
                <type:pair key="sticky">
                  <type:bool>true</type:bool>
                </type:pair>
              </xsl:if>
            </type:dictionary>
          </xsl:where-populated>
        </type:pair>
        <xsl:for-each select="t:length-value(@start-indent) ! t:subtract(., $body-indent)[not(t:is-zero(.))]">
          <type:pair key="indent">
            <xsl:apply-templates select="." mode="length"/>
          </type:pair>
        </xsl:for-each>
      </type:dictionary>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="simplify"/>
  </xsl:template>

  <xsl:variable name="toc-styles" as="element(type:dictionary)">
    <xsl:call-template name="toc-style-dictionary">
      <xsl:with-param name="prefix" select="'toc'"/>
    </xsl:call-template>
  </xsl:variable>
  <xsl:variable name="has-toc-styles" select="exists($toc-styles/*)" as="xs:boolean"/>

  <!-- Kinds of chapters that start with a table of contents, and the styles of its entries. -->
  <xsl:variable name="layout-kinds" as="xs:string*"
                select="$chapter-kinds[$theme(. || '-layout') = 'MINITOC']
                                      [not($theme('style-' || . || '-toc') = false())]"/>
  <xsl:variable name="layout-styles" as="element(type:pair)*">
    <xsl:for-each select="$layout-kinds">
      <type:pair key="{.}">
        <xsl:call-template name="toc-style-dictionary">
          <xsl:with-param name="prefix" select=". || '-toc'"/>
        </xsl:call-template>
      </type:pair>
    </xsl:for-each>
  </xsl:variable>
  <xsl:variable name="has-layout-styles" select="exists($layout-styles/type:dictionary/*)" as="xs:boolean"/>

  <xsl:template name="toc-styles" as="element(code:group)*">
    <xsl:if test="$has-toc-styles or $has-layout-styles">
      <xsl:sequence select="$toc-entry-function"/>
    </xsl:if>
    <xsl:if test="$has-toc-styles">
      <code:group>
        <code:let name="toc-styles">
          <xsl:sequence select="$toc-styles"/>
        </code:let>
      </code:group>
    </xsl:if>
  </xsl:template>

  <xsl:template name="toc-rules" as="element()*">
    <xsl:variable name="title-style" as="element(type:dictionary)">
      <xsl:apply-templates select="$first-topic-style" mode="title-style"/>
    </xsl:variable>
    <xsl:variable name="has-toc-title-style" select="$has-title-styles and exists($title-style/*)" as="xs:boolean"/>
    <code:set>
      <model:outline>
        <xsl:for-each select="$theme ?style-toc-maximum-level">
          <code:argument name="depth">
            <type:int>{.}</type:int>
          </code:argument>
        </xsl:for-each>
        <xsl:if test="$has-toc-styles or $has-layout-styles">
          <code:argument name="indent">
            <type:length>0pt</type:length>
          </code:argument>
        </xsl:if>
      </model:outline>
    </code:set>
    <xsl:if test="$has-toc-styles or $has-toc-title-style">
      <code:show>
        <code:selector>
          <code:variable name="outline"/>
        </code:selector>
        <code:function>
          <code:parameter name="it"/>
          <code:block>
            <code:comment>Lists of topics in a chapter have no title, and their own style</code:comment>
            <code:if inline="true">
              <code:test>
                <op:eq>
                  <code:field name="title">
                    <code:variable name="it"/>
                  </code:field>
                  <type:none/>
                </op:eq>
              </code:test>
              <code:then>
                <code:return>
                  <code:variable name="it"/>
                </code:return>
              </code:then>
            </code:if>
            <xsl:if test="$has-toc-styles">
              <code:show>
                <code:selector>
                  <code:field name="entry">
                    <code:variable name="outline"/>
                  </code:field>
                </code:selector>
                <code:method name="with">
                  <code:variable name="toc-entry"/>
                  <code:argument><code:variable name="toc-styles"/></code:argument>
                </code:method>
              </code:show>
            </xsl:if>
            <xsl:if test="$has-toc-title-style">
              <code:show>
                <code:selector>
                  <code:variable name="heading"/>
                </code:selector>
                <code:method name="with">
                  <code:variable name="styled-title"/>
                  <code:argument>
                    <xsl:sequence select="$title-style"/>
                  </code:argument>
                </code:method>
              </code:show>
            </xsl:if>
            <code:variable name="it"/>
          </code:block>
        </code:function>
      </code:show>
    </xsl:if>
  </xsl:template>

  <xsl:template name="chapter-introduction" as="element(code:group)*">
    <xsl:if test="$has-layout-styles">
      <code:group>
        <code:let name="chapter-toc-styles">
          <type:dictionary break-items="true">
            <xsl:sequence select="$layout-styles"/>
          </type:dictionary>
        </code:let>
      </code:group>
    </xsl:if>
    <xsl:if test="exists($layout-kinds)">
      <code:group>
        <code:let name="chapter-introduction">
          <code:parameters>
            <code:parameter name="kind">
              <type:str>chapter</type:str>
            </code:parameter>
            <code:parameter name="body"/>
          </code:parameters>
          <code:block>
            <code:variable name="body"/>
            <code:let name="depths">
              <type:dictionary>
                <xsl:for-each select="$layout-kinds">
                  <xsl:variable name="maximum" as="xs:integer"
                                select="($theme('style-' || . || '-toc-maximum-level') ! xs:integer(.), 5)[1]"/>
                  <type:pair key="{.}">
                    <type:int>{min(($maximum + 1, 6))}</type:int>
                  </type:pair>
                </xsl:for-each>
              </type:dictionary>
            </code:let>
            <code:if>
              <code:test>
                <op:in>
                  <code:variable name="kind"/>
                  <code:variable name="depths"/>
                </op:in>
              </code:test>
              <code:then>
                <xsl:if test="$has-layout-styles">
                  <code:show>
                    <code:selector>
                      <code:field name="entry">
                        <code:variable name="outline"/>
                      </code:field>
                    </code:selector>
                    <code:method name="with">
                      <code:variable name="toc-entry"/>
                      <code:argument>
                        <code:method name="at">
                          <code:variable name="chapter-toc-styles"/>
                          <code:argument><code:variable name="kind"/></code:argument>
                        </code:method>
                      </code:argument>
                    </code:method>
                  </code:show>
                </xsl:if>
                <layout:block>
                  <code:argument name="above">
                    <op:add>
                      <type:length>1em</type:length>
                      <code:variable name="leading"/>
                    </op:add>
                  </code:argument>
                  <code:argument name="below">
                    <op:add>
                      <type:length>1em</type:length>
                      <code:variable name="leading"/>
                    </op:add>
                  </code:argument>
                  <code:argument>
                    <tpl:topics-in-chapter>
                      <code:argument name="title">
                        <type:none/>
                      </code:argument>
                      <code:argument name="depth">
                        <code:method name="at">
                          <code:variable name="depths"/>
                          <code:argument><code:variable name="kind"/></code:argument>
                        </code:method>
                      </code:argument>
                    </tpl:topics-in-chapter>
                  </code:argument>
                </layout:block>
              </code:then>
            </code:if>
          </code:block>
        </code:let>
      </code:group>
    </xsl:if>
  </xsl:template>

</xsl:stylesheet>
