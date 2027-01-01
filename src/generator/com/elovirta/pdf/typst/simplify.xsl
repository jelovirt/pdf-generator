<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                exclude-result-prefixes="#all">

  <!--
    Simplifies a syntax tree. The templates that build the tree don't check if the theme sets a value, so the tree can
    have arguments and dictionary entries without a value, and rules without arguments. This mode removes them.
  -->

  <xsl:mode name="simplify" on-no-match="shallow-copy"/>

  <xsl:template match="code:argument | type:pair | code:set | code:set/*" mode="simplify">
    <xsl:where-populated>
      <xsl:next-match/>
    </xsl:where-populated>
  </xsl:template>

  <xsl:template match="code:method[@name = 'with']" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[code:argument]"/>
  </xsl:template>

  <xsl:template match="code:show | code:let" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[* except (code:selector | code:parameters | code:pattern)]"/>
  </xsl:template>

  <xsl:template match="code:group" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[* except code:comment]"/>
  </xsl:template>

  <!-- A function that only returns its parameter has no effect in a show rule. -->
  <xsl:template match="code:show/code:function" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[not(code:block[count(*) eq 1]/code:variable/@name = code:parameter/@name)]"/>
  </xsl:template>

  <!-- With these operators, the result for a single value is the value. With others, such as subtract, it isn't. -->
  <xsl:template match="(op:add | op:multiply | op:and | op:or)[count(*) eq 1]" mode="simplify">
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

</xsl:stylesheet>
