<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:std="http://com.elovirta.pdf/typst/std"
                xmlns:tpl="http://com.elovirta.pdf/typst/template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Rules and expressions that all styles use. -->

  <!-- Rules for text in a line. -->
  <xsl:template match="style" mode="inline-rules" as="element(t:show)*">
    <xsl:param name="selector" as="element(t:selector)"/>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:text>
          <xsl:apply-templates select="." mode="text"/>
        </std:text>
      </t:set>
    </t:show>
    <xsl:for-each select="t:text-functions(.)">
      <t:show>
        <xsl:sequence select="$selector"/>
        <t:variable name="{.}"/>
      </t:show>
    </xsl:for-each>
    <t:show>
      <xsl:sequence select="$selector"/>
      <std:highlight method="with">
        <t:arg name="fill">
          <xsl:apply-templates select="@background-color" mode="color"/>
        </t:arg>
      </std:highlight>
    </t:show>
  </xsl:template>

  <!-- Rules for blocks. -->
  <xsl:template match="style" mode="block-rules" as="element(t:show)*">
    <xsl:param name="selector" as="element(t:selector)"/>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:text>
          <xsl:apply-templates select="." mode="text"/>
        </std:text>
      </t:set>
    </t:show>
    <xsl:for-each select="t:text-functions(.)">
      <t:show>
        <xsl:sequence select="$selector"/>
        <t:variable name="{.}"/>
      </t:show>
    </xsl:for-each>
    <xsl:for-each select="t:leading(.)">
      <t:show>
        <xsl:sequence select="$selector"/>
        <t:set>
          <std:par>
            <t:arg name="leading">
              <t:length>{t:format-length(.)}</t:length>
            </t:arg>
          </std:par>
        </t:set>
      </t:show>
    </xsl:for-each>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:align>
          <xsl:apply-templates select="@text-align" mode="alignment"/>
        </std:align>
      </t:set>
    </t:show>
    <xsl:if test="@text-align = 'justify'">
      <t:show>
        <xsl:sequence select="$selector"/>
        <t:set>
          <std:par>
            <t:arg name="justify">
              <t:literal>true</t:literal>
            </t:arg>
          </std:par>
        </t:set>
      </t:show>
    </xsl:if>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:block>
          <xsl:apply-templates select="." mode="block"/>
        </std:block>
      </t:set>
    </t:show>
    <t:show>
      <xsl:sequence select="$selector"/>
      <tpl:indented method="with">
        <xsl:apply-templates select="@start-indent, @end-indent" mode="indentation"/>
      </tpl:indented>
    </t:show>
  </xsl:template>

  <!--
    Argument for the indentation of a block. In XSL-FO, the indentation is the distance to the content, and padding is
    outside of it. An absolute start-indent includes the indentation of the body text.
  -->
  <xsl:template match="@start-indent | @end-indent" mode="indentation" as="element(t:arg)?">
    <xsl:variable name="side" select="substring-before(name(), '-')" as="xs:string"/>
    <xsl:variable name="parent" as="map(*)"
                  select="if ($side eq 'start' and not(contains(., 'from-parent'))) then $body-indent else $t:zero"/>
    <xsl:variable name="padding" select="(t:padding(.., $side), $t:zero)[1]" as="map(*)"/>
    <xsl:for-each select="t:length-value(.) ! t:subtract(t:subtract(., $parent), $padding)[not(t:is-zero(.))]">
      <t:arg name="{$t:sides($side)}">
        <t:length>{t:format-length(.)}</t:length>
      </t:arg>
    </xsl:for-each>
  </xsl:template>

  <!-- Block rules for DITA elements that have a label with their name. -->
  <xsl:template name="labeled-blocks" as="element(t:show)*">
    <xsl:param name="names" as="xs:string+"/>
    <xsl:for-each select="$names">
      <xsl:apply-templates select="t:style(.)" mode="block-rules">
        <xsl:with-param name="selector" as="element(t:selector)">
          <t:selector>
            <t:label name="dita:{.}"/>
          </t:selector>
        </xsl:with-param>
      </xsl:apply-templates>
    </xsl:for-each>
  </xsl:template>

  <!-- Convert an argument to a dictionary entry, for styles that Typst code spreads into the arguments of a call. -->
  <xsl:template match="t:arg" mode="entry" as="element(t:entry)">
    <t:entry key="{@name}">
      <xsl:sequence select="*"/>
    </t:entry>
  </xsl:template>

  <!-- Apply text properties to an expression. -->
  <xsl:template match="style" mode="styled" as="element()">
    <xsl:param name="expression" as="element()"/>
    <xsl:variable name="arguments" as="element(t:arg)*">
      <xsl:apply-templates select="." mode="text"/>
    </xsl:variable>
    <xsl:apply-templates select="." mode="drawn">
      <xsl:with-param name="expression" as="element()">
        <xsl:choose>
          <xsl:when test="exists($arguments)">
            <std:text>
              <xsl:sequence select="$arguments, $expression"/>
            </std:text>
          </xsl:when>
          <xsl:otherwise>
            <xsl:sequence select="$expression"/>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <!-- Apply the functions that change text, such as underline, to an expression. -->
  <xsl:template match="style" mode="drawn" as="element()">
    <xsl:param name="expression" as="element()"/>
    <xsl:iterate select="t:text-functions(.)">
      <xsl:param name="result" select="$expression" as="element()"/>
      <xsl:on-completion>
        <xsl:sequence select="$result"/>
      </xsl:on-completion>
      <xsl:next-iteration>
        <xsl:with-param name="result" as="element()">
          <xsl:element name="std:{.}">
            <xsl:sequence select="$result"/>
          </xsl:element>
        </xsl:with-param>
      </xsl:next-iteration>
    </xsl:iterate>
  </xsl:template>

</xsl:stylesheet>
