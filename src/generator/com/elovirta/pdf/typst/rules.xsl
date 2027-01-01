<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:model="com.elovirta.typst.model"
                xmlns:text="com.elovirta.typst.text"
                xmlns:layout="com.elovirta.typst.layout"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!-- Rules and expressions that all styles use. -->

  <!-- Rules for text in a line. -->
  <xsl:template match="style" mode="inline-rules" as="element(code:show)*">
    <xsl:param name="selector" as="element(code:selector)"/>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <text:text>
          <xsl:apply-templates select="." mode="text"/>
        </text:text>
      </code:set>
    </code:show>
    <xsl:for-each select="t:text-functions(.)">
      <code:show>
        <xsl:sequence select="$selector"/>
        <code:variable name="{.}"/>
      </code:show>
    </xsl:for-each>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:method name="with">
        <code:variable name="highlight"/>
        <code:argument name="fill">
          <xsl:apply-templates select="@background-color" mode="color"/>
        </code:argument>
      </code:method>
    </code:show>
  </xsl:template>

  <!-- Rules for blocks. -->
  <xsl:template match="style" mode="block-rules" as="element(code:show)*">
    <xsl:param name="selector" as="element(code:selector)"/>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <text:text>
          <xsl:apply-templates select="." mode="text"/>
        </text:text>
      </code:set>
    </code:show>
    <xsl:for-each select="t:text-functions(.)">
      <code:show>
        <xsl:sequence select="$selector"/>
        <code:variable name="{.}"/>
      </code:show>
    </xsl:for-each>
    <xsl:for-each select="t:leading(.)">
      <code:show>
        <xsl:sequence select="$selector"/>
        <code:set>
          <model:par>
            <code:argument name="leading">
              <xsl:apply-templates select="." mode="length"/>
            </code:argument>
          </model:par>
        </code:set>
      </code:show>
    </xsl:for-each>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <layout:align>
          <code:argument>
            <xsl:apply-templates select="@text-align" mode="alignment"/>
          </code:argument>
        </layout:align>
      </code:set>
    </code:show>
    <xsl:if test="@text-align = 'justify'">
      <code:show>
        <xsl:sequence select="$selector"/>
        <code:set>
          <model:par>
            <code:argument name="justify">
              <type:bool>true</type:bool>
            </code:argument>
          </model:par>
        </code:set>
      </code:show>
    </xsl:if>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <layout:block>
          <xsl:apply-templates select="." mode="block"/>
        </layout:block>
      </code:set>
    </code:show>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:method name="with">
        <code:variable name="indented"/>
        <xsl:apply-templates select="@start-indent, @end-indent" mode="indentation"/>
      </code:method>
    </code:show>
  </xsl:template>

  <!--
    Argument for the indentation of a block. In XSL-FO, the indentation is the distance to the content, and padding is
    outside of it. An absolute start-indent includes the indentation of the body text.
  -->
  <xsl:template match="@start-indent | @end-indent" mode="indentation" as="element(code:argument)?">
    <xsl:variable name="side" select="substring-before(name(), '-')" as="xs:string"/>
    <xsl:variable name="parent" as="map(*)"
                  select="if ($side eq 'start' and not(contains(., 'from-parent'))) then $body-indent else $t:zero"/>
    <xsl:variable name="padding" select="(t:padding(.., $side), $t:zero)[1]" as="map(*)"/>
    <xsl:for-each select="t:length-value(.) ! t:subtract(t:subtract(., $parent), $padding)[not(t:is-zero(.))]">
      <code:argument name="{$t:sides($side)}">
        <xsl:apply-templates select="." mode="length"/>
      </code:argument>
    </xsl:for-each>
  </xsl:template>

  <!-- Block rules for DITA elements that have a label with their name. -->
  <xsl:template name="labeled-blocks" as="element(code:show)*">
    <xsl:param name="names" as="xs:string+"/>
    <xsl:for-each select="$names">
      <xsl:apply-templates select="t:style(.)" mode="block-rules">
        <xsl:with-param name="selector" as="element(code:selector)">
          <code:selector>
            <type:label>dita:{.}</type:label>
          </code:selector>
        </xsl:with-param>
      </xsl:apply-templates>
    </xsl:for-each>
  </xsl:template>

  <!-- Convert an argument to a dictionary entry, for styles that Typst code spreads into the arguments of a call. -->
  <xsl:template match="code:argument" mode="entry" as="element(type:pair)">
    <type:pair key="{@name}">
      <xsl:sequence select="*"/>
    </type:pair>
  </xsl:template>

  <!-- Apply text properties to an expression. -->
  <xsl:template match="style" mode="styled" as="element()">
    <xsl:param name="expression" as="element()"/>
    <xsl:variable name="arguments" as="element(code:argument)*">
      <xsl:apply-templates select="." mode="text"/>
    </xsl:variable>
    <xsl:apply-templates select="." mode="drawn">
      <xsl:with-param name="expression" as="element()">
        <xsl:choose>
          <xsl:when test="exists($arguments)">
            <text:text>
              <xsl:sequence select="$arguments"/>
              <code:argument>
                <xsl:sequence select="$expression"/>
              </code:argument>
            </text:text>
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
          <xsl:element name="text:{.}">
            <code:argument>
              <xsl:sequence select="$result"/>
            </code:argument>
          </xsl:element>
        </xsl:with-param>
      </xsl:next-iteration>
    </xsl:iterate>
  </xsl:template>

</xsl:stylesheet>
