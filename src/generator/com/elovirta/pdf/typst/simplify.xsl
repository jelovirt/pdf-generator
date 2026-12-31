<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                exclude-result-prefixes="t op">

  <!--
    Simplifies a syntax tree. The templates that build the tree don't check if the theme sets a value, so the tree can
    have arguments and dictionary entries without a value, and rules without arguments. This mode removes them.
  -->

  <xsl:mode name="simplify" on-no-match="shallow-copy"/>

  <xsl:template match="t:arg | t:entry | t:set | t:set/* | *[@method = 'with']" mode="simplify">
    <xsl:where-populated>
      <xsl:next-match/>
    </xsl:where-populated>
  </xsl:template>

  <xsl:template match="t:show | t:let" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[* except (t:selector | t:params | t:pattern)]"/>
  </xsl:template>

  <xsl:template match="t:group" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[* except t:comment]"/>
  </xsl:template>

  <!-- A function that only returns its parameter has no effect in a show rule. -->
  <xsl:template match="t:show/t:function" mode="simplify">
    <xsl:variable name="copy" as="element()">
      <xsl:next-match/>
    </xsl:variable>
    <xsl:sequence select="$copy[not(t:code-block[count(*) eq 1]/t:variable/@name = t:params/t:param/@name)]"/>
  </xsl:template>

  <!-- With these operators, the result for a single value is the value. With others, such as subtract, it isn't. -->
  <xsl:template match="(op:add | op:multiply | op:and | op:or)[count(*) eq 1]" mode="simplify">
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

</xsl:stylesheet>
