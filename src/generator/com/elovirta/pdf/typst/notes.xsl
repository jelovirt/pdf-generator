<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:tpl="http://com.elovirta.pdf/typst/template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Notes. -->

  <xsl:variable name="note-types" as="xs:string+"
                select="'note', 'notice', 'tip', 'fastpath', 'restriction', 'important', 'remember', 'attention', 'caution',
                        'danger', 'warning', 'trouble', 'other'"/>

  <xsl:template name="note-rules" as="element(t:show)*">
    <!-- The note function draws the background and the borders. -->
    <xsl:variable name="note" as="element(style)">
      <style>
        <xsl:sequence select="t:style('note')/@*[not(name() = 'background-color' or starts-with(name(), 'border-'))]"/>
      </style>
    </xsl:variable>
    <xsl:variable name="label" as="element(style)">
      <style>
        <xsl:sequence select="t:style('note-label')/(@* except (@font-weight[. = 'bold'], @color, @background-color))"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$note" mode="block-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <t:label name="dita:note"/>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:apply-templates select="$label" mode="inline-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <t:label name="dita:note-label"/>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:call-template name="labeled-blocks">
      <xsl:with-param name="names" select="'typeofhazard', 'consequence', 'howtoavoid'"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Function that gets a note type, and returns a value. The result is empty if no type has one. -->
  <xsl:template name="by-note-type" as="element(t:function)?">
    <!-- Values of note types. -->
    <xsl:param name="types" as="element(t:entry)*"/>
    <!-- Value of the types that have no value of their own. -->
    <xsl:param name="common" as="element()?"/>
    <!-- Value if there is no common value. -->
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="distinct" select="$types[*][not(deep-equal(*, $common))]" as="element(t:entry)*"/>
    <xsl:if test="exists(($distinct, $common))">
      <t:function>
        <t:params>
          <t:param name="type"/>
        </t:params>
        <xsl:choose>
          <xsl:when test="exists($distinct)">
            <t:method name="at">
              <t:dictionary>
                <xsl:sequence select="$distinct"/>
              </t:dictionary>
              <t:variable name="type"/>
              <t:arg name="default">
                <xsl:sequence select="($common, $default)[1]"/>
              </t:arg>
            </t:method>
          </xsl:when>
          <xsl:otherwise>
            <xsl:sequence select="$common"/>
          </xsl:otherwise>
        </xsl:choose>
      </t:function>
    </xsl:if>
  </xsl:template>

  <xsl:template name="note-functions" as="element(t:group)?">
    <xsl:variable name="arguments" as="element(t:arg)*">
      <xsl:where-populated>
        <t:arg name="color">
          <xsl:call-template name="by-note-type">
            <xsl:with-param name="types" as="element(t:entry)*">
              <xsl:for-each select="$note-types">
                <t:entry key="{.}">
                  <xsl:apply-templates select="t:properties('style-note-' || . || '-label')/@color" mode="color"/>
                </t:entry>
              </xsl:for-each>
            </xsl:with-param>
            <xsl:with-param name="common" as="element()?">
              <xsl:apply-templates select="t:style('note-label')/@color" mode="color"/>
            </xsl:with-param>
            <xsl:with-param name="default" as="element()">
              <tpl:note-color>
                <t:variable name="type"/>
              </tpl:note-color>
            </xsl:with-param>
          </xsl:call-template>
        </t:arg>
        <t:arg name="fill">
          <xsl:call-template name="by-note-type">
            <xsl:with-param name="types" as="element(t:entry)*">
              <xsl:for-each select="$note-types">
                <t:entry key="{.}">
                  <xsl:apply-templates select="t:properties('style-note-' || .)/@background-color" mode="color"/>
                </t:entry>
              </xsl:for-each>
            </xsl:with-param>
            <xsl:with-param name="common" as="element()?">
              <xsl:apply-templates select="t:style('note')/@background-color" mode="color"/>
            </xsl:with-param>
            <xsl:with-param name="default" as="element()">
              <t:literal>none</t:literal>
            </xsl:with-param>
          </xsl:call-template>
        </t:arg>
        <t:arg name="stroke">
          <xsl:call-template name="by-note-type">
            <xsl:with-param name="types" as="element(t:entry)*">
              <xsl:for-each select="$note-types">
                <t:entry key="{.}">
                  <xsl:apply-templates select="t:properties('style-note-' || .)" mode="stroke"/>
                </t:entry>
              </xsl:for-each>
            </xsl:with-param>
            <xsl:with-param name="common" as="element()?">
              <xsl:apply-templates select="t:style('note')" mode="stroke"/>
            </xsl:with-param>
            <xsl:with-param name="default" as="element()">
              <t:dictionary>
                <t:entry key="left">
                  <op:add>
                    <t:length>2pt</t:length>
                    <tpl:note-color>
                      <t:variable name="type"/>
                    </tpl:note-color>
                  </op:add>
                </t:entry>
              </t:dictionary>
            </xsl:with-param>
          </xsl:call-template>
        </t:arg>
      </xsl:where-populated>
    </xsl:variable>
    <xsl:if test="exists($arguments)">
      <t:group>
        <t:let name="note">
          <tpl:note method="with" break="true">
            <xsl:sequence select="$arguments"/>
          </tpl:note>
        </t:let>
        <t:let name="hazard-statement">
          <tpl:hazard-statement method="with">
            <t:arg name="note">
              <t:variable name="note"/>
            </t:arg>
          </tpl:hazard-statement>
        </t:let>
      </t:group>
    </xsl:if>
  </xsl:template>

</xsl:stylesheet>
