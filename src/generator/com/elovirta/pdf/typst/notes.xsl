<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:tpl="com.elovirta.typst.template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Notes. -->

  <xsl:variable name="note-types" as="xs:string+"
                select="'note', 'notice', 'tip', 'fastpath', 'restriction', 'important', 'remember', 'attention', 'caution',
                        'danger', 'warning', 'trouble', 'other'"/>

  <xsl:template name="note-rules" as="element(code:show)*">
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
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <type:label>dita:note</type:label>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:apply-templates select="$label" mode="inline-rules">
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <type:label>dita:note-label</type:label>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:call-template name="labeled-blocks">
      <xsl:with-param name="names" select="'typeofhazard', 'consequence', 'howtoavoid'"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Function that gets a note type, and returns a value. The result is empty if no type has one. -->
  <xsl:template name="by-note-type" as="element(code:function)?">
    <!-- Values of note types. -->
    <xsl:param name="types" as="element(type:pair)*"/>
    <!-- Value of the types that have no value of their own. -->
    <xsl:param name="common" as="element()?"/>
    <!-- Value if there is no common value. -->
    <xsl:param name="default" as="element()"/>
    <xsl:variable name="distinct" select="$types[*][not(deep-equal(*, $common))]" as="element(type:pair)*"/>
    <xsl:if test="exists(($distinct, $common))">
      <code:function>
        <code:parameter name="type"/>
        <xsl:choose>
          <xsl:when test="exists($distinct)">
            <code:method name="at">
              <type:dictionary>
                <xsl:sequence select="$distinct"/>
              </type:dictionary>
              <code:argument><code:variable name="type"/></code:argument>
              <code:argument name="default">
                <xsl:sequence select="($common, $default)[1]"/>
              </code:argument>
            </code:method>
          </xsl:when>
          <xsl:otherwise>
            <xsl:sequence select="$common"/>
          </xsl:otherwise>
        </xsl:choose>
      </code:function>
    </xsl:if>
  </xsl:template>

  <xsl:template name="note-functions" as="element(code:group)?">
    <xsl:variable name="arguments" as="element(code:argument)*">
      <xsl:where-populated>
        <code:argument name="color">
          <xsl:call-template name="by-note-type">
            <xsl:with-param name="types" as="element(type:pair)*">
              <xsl:for-each select="$note-types">
                <type:pair key="{.}">
                  <xsl:apply-templates select="t:properties('style-note-' || . || '-label')/@color" mode="color"/>
                </type:pair>
              </xsl:for-each>
            </xsl:with-param>
            <xsl:with-param name="common" as="element()?">
              <xsl:apply-templates select="t:style('note-label')/@color" mode="color"/>
            </xsl:with-param>
            <xsl:with-param name="default" as="element()">
              <tpl:note-color>
                <code:argument><code:variable name="type"/></code:argument>
              </tpl:note-color>
            </xsl:with-param>
          </xsl:call-template>
        </code:argument>
        <code:argument name="fill">
          <xsl:call-template name="by-note-type">
            <xsl:with-param name="types" as="element(type:pair)*">
              <xsl:for-each select="$note-types">
                <type:pair key="{.}">
                  <xsl:apply-templates select="t:properties('style-note-' || .)/@background-color" mode="color"/>
                </type:pair>
              </xsl:for-each>
            </xsl:with-param>
            <xsl:with-param name="common" as="element()?">
              <xsl:apply-templates select="t:style('note')/@background-color" mode="color"/>
            </xsl:with-param>
            <xsl:with-param name="default" as="element()">
              <type:none/>
            </xsl:with-param>
          </xsl:call-template>
        </code:argument>
        <code:argument name="stroke">
          <xsl:call-template name="by-note-type">
            <xsl:with-param name="types" as="element(type:pair)*">
              <xsl:for-each select="$note-types">
                <type:pair key="{.}">
                  <xsl:apply-templates select="t:properties('style-note-' || .)" mode="stroke"/>
                </type:pair>
              </xsl:for-each>
            </xsl:with-param>
            <xsl:with-param name="common" as="element()?">
              <xsl:apply-templates select="t:style('note')" mode="stroke"/>
            </xsl:with-param>
            <xsl:with-param name="default" as="element()">
              <type:dictionary>
                <type:pair key="left">
                  <op:add>
                    <type:length>2pt</type:length>
                    <tpl:note-color>
                      <code:argument><code:variable name="type"/></code:argument>
                    </tpl:note-color>
                  </op:add>
                </type:pair>
              </type:dictionary>
            </xsl:with-param>
          </xsl:call-template>
        </code:argument>
      </xsl:where-populated>
    </xsl:variable>
    <xsl:if test="exists($arguments)">
      <code:group>
        <code:let name="note">
          <code:method name="with" break-items="true">
            <code:variable name="note"/>
            <xsl:sequence select="$arguments"/>
          </code:method>
        </code:let>
        <code:let name="hazard-statement">
          <code:method name="with">
            <code:variable name="hazard-statement"/>
            <code:argument name="note">
              <code:variable name="note"/>
            </code:argument>
          </code:method>
        </code:let>
      </code:group>
    </xsl:if>
  </xsl:template>

</xsl:stylesheet>
