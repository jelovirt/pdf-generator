<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:tpl="http://com.elovirta.pdf/typst/template"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!--
    Generates a template for the com.elovirta.typst plug-in.

    The template extends base.typ, which the plug-in puts in the same directory, and has only the rules for values that
    the theme sets. The conversion has three steps:

    1. This stylesheet builds a syntax tree of the template. It can have rules for values that the theme doesn't set.
    2. The simplify mode removes those rules.
    3. The typst mode converts the tree to Typst code.
  -->

  <xsl:import href="../common/properties.xsl"/>
  <xsl:import href="values.xsl"/>
  <xsl:import href="functions.xsl"/>
  <xsl:import href="simplify.xsl"/>
  <xsl:import href="ast2typ.xsl"/>

  <xsl:include href="rules.xsl"/>
  <xsl:include href="page.xsl"/>
  <xsl:include href="titles.xsl"/>
  <xsl:include href="toc.xsl"/>
  <xsl:include href="elements.xsl"/>
  <xsl:include href="notes.xsl"/>
  <xsl:include href="cover.xsl"/>

  <xsl:output method="text" encoding="UTF-8"/>

  <!-- The theme, with numbers as strings, because most properties can have both. -->
  <xsl:variable name="theme" as="map(*)"
                select="map:for-each(., function($key, $value) {
                          map{ $key: if ($value instance of xs:numeric) then string($value) else $value }
                        }) => map:merge()"/>

  <xsl:template match=".[. instance of map(*)]">
    <xsl:variable name="definitions" as="element(t:group)*">
      <xsl:variable name="groups" as="element(t:group)*">
        <xsl:call-template name="definitions"/>
      </xsl:variable>
      <xsl:apply-templates select="$groups" mode="use-variables"/>
    </xsl:variable>
    <xsl:variable name="document" as="element(t:document)">
      <t:document>
        <t:group>
          <t:comment>Generated from a theme file by the com.elovirta.pdf plug-in.</t:comment>
          <t:import src="base.typ"/>
        </t:group>
        <xsl:where-populated>
          <t:group>
            <xsl:sequence select="$theme-variables[@name = $definitions//t:variable/@name]"/>
          </t:group>
        </xsl:where-populated>
        <xsl:sequence select="$definitions"/>
      </t:document>
    </xsl:variable>
    <xsl:apply-templates select="$document" mode="typst"/>
    <xsl:text>&#xA;</xsl:text>
  </xsl:template>

  <!-- All definitions of the template, simplified. -->
  <xsl:template name="definitions" as="element(t:group)*">
    <xsl:variable name="theme-function" as="element(t:group)">
      <xsl:call-template name="theme-function"/>
    </xsl:variable>
    <xsl:variable name="groups" as="element(t:group)*">
      <xsl:call-template name="common-variables"/>
      <xsl:sequence select="
        $indented-function[$theme-function//tpl:indented],
        $margin-block-function[$theme-function//tpl:margin-block]"/>
      <xsl:call-template name="title-number"/>
      <xsl:call-template name="title-styles"/>
      <xsl:call-template name="toc-styles"/>
      <xsl:sequence select="$theme-function"/>
      <xsl:call-template name="title-page"/>
      <xsl:call-template name="chapter-introduction"/>
      <xsl:call-template name="note-functions"/>
      <xsl:call-template name="table-function"/>
      <xsl:call-template name="other-functions"/>
      <xsl:call-template name="document-template"/>
    </xsl:variable>
    <xsl:apply-templates select="$groups" mode="simplify"/>
  </xsl:template>

  <!-- ===== Theme values ===== -->

  <!-- Properties without the suffix of keeps and spaces, such as ".within-page". -->
  <xsl:variable name="style-properties" as="xs:string*"
                select="distinct-values(($allProperties ! replace(., '\..+$', ''), 'padding'))"/>

  <!-- Get the properties that start with a prefix, such as "style-note". -->
  <xsl:function name="t:properties" as="element(style)">
    <xsl:param name="prefix" as="xs:string"/>
    <style>
      <xsl:for-each-group select="map:keys($theme)[starts-with(., $prefix || '-')]"
                          group-by="replace(substring-after(., $prefix || '-'), '\.(within-\w+|optimum)$', '')">
        <xsl:if test="current-grouping-key() = $style-properties and exists($theme(current-group()[1]))">
          <xsl:attribute name="{current-grouping-key()}" select="$theme(current-group()[1])"/>
        </xsl:if>
      </xsl:for-each-group>
    </style>
  </xsl:function>

  <!-- Get a style with the properties of the style that it extends. -->
  <xsl:function name="t:style" as="element(style)">
    <xsl:param name="name" as="xs:string"/>
    <xsl:variable name="extends" select="$theme('style-' || $name || '-extends')" as="xs:string?"/>
    <style>
      <xsl:sequence select="$extends[. ne $name] ! t:style(.)/@*, t:properties('style-' || $name)/@*"/>
    </style>
  </xsl:function>

  <!-- Convert the content of a header, a label, or a separator to an expression. -->
  <xsl:template name="content" as="element()">
    <xsl:param name="content" as="array(*)"/>
    <xsl:param name="fields" select="map{}" as="map(xs:string, element())"/>
    <xsl:variable name="parts" as="element()*">
      <xsl:for-each select="$content?*">
        <xsl:choose>
          <xsl:when test=".?kind eq 'text'">
            <t:string>{.?value}</t:string>
          </xsl:when>
          <xsl:when test=".?kind eq 'field' and map:contains($fields, .?value)">
            <xsl:sequence select="$fields(.?value)"/>
          </xsl:when>
          <xsl:otherwise>
            <xsl:message>Content {.?kind} '{.?value}' is not supported</xsl:message>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:for-each>
      <xsl:on-empty>
        <t:literal>none</t:literal>
      </xsl:on-empty>
    </xsl:variable>
    <xsl:iterate select="tail($parts)">
      <xsl:param name="sum" select="head($parts)" as="element()"/>
      <xsl:on-completion select="$sum"/>
      <xsl:next-iteration>
        <xsl:with-param name="sum" as="element()">
          <op:add>
            <xsl:sequence select="$sum, ."/>
          </op:add>
        </xsl:with-param>
      </xsl:next-iteration>
    </xsl:iterate>
  </xsl:template>

  <!-- Names of the fields in a theme, and the variables in a header or a footer that have the values. -->
  <xsl:variable name="running-fields" as="map(xs:string, element())">
    <xsl:map>
      <xsl:for-each select="'title', 'chapter', 'chapter-title', 'chapter-number', 'appendix', 'appendix-title',
                            'appendix-number', 'part', 'part-title', 'part-number', 'chapter-or-part-or-appendix',
                            'folio', 'page-number', 'page-count', 'folio-with-total', 'year'">
        <xsl:map-entry key=".">
          <t:field name="{.}">
            <t:variable name="fields"/>
          </t:field>
        </xsl:map-entry>
      </xsl:for-each>
    </xsl:map>
  </xsl:variable>

  <xsl:variable name="body" select="t:style('body')" as="element(style)"/>
  <!-- In the PDF plug-in, the font of the body text doesn't apply to titles, captions, and the cover. -->
  <xsl:variable name="has-title-font" select="exists($body/@font-family)" as="xs:boolean"/>
  <xsl:variable name="body-size" as="map(*)"
                select="(t:parse-length($body/@font-size)[empty(.('em')) and empty(.('%'))], map{ 'pt': 11 })[1]"/>
  <!-- Distance of the body text from the page margin. Titles are not indented. -->
  <xsl:variable name="body-indent" select="(t:length-value($body/@start-indent), $t:zero)[1]" as="map(*)"/>
  <xsl:variable name="has-indent" select="not(t:is-zero($body-indent))" as="xs:boolean"/>

  <xsl:template name="common-variables" as="element(t:group)">
    <t:group>
      <t:comment>Space between lines of text.</t:comment>
      <t:let name="leading">
        <t:length>{(t:leading($body) ! t:format-length(.), '0.65em')[1]}</t:length>
      </t:let>
      <xsl:if test="$has-indent">
        <t:comment>Distance of the text from the left page margin. Titles start at the margin.</t:comment>
        <t:let name="body-indent">
          <t:length>{t:format-length($body-indent)}</t:length>
        </t:let>
      </xsl:if>
      <xsl:if test="$has-title-font">
        <t:comment>Font of titles, captions, and the title page, if they have no font of their own.</t:comment>
        <t:let name="title-font">
          <xsl:apply-templates select="'sans-serif'" mode="font"/>
        </t:let>
      </xsl:if>
    </t:group>
  </xsl:template>

  <!-- ===== Theme function ===== -->

  <xsl:template name="theme-function" as="element(t:group)">
    <xsl:variable name="group" as="element(t:group)">
      <t:group>
        <t:let name="theme">
          <t:params>
            <t:param name="body"/>
          </t:params>
          <t:code-block>
            <t:group>
              <xsl:call-template name="page-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="body-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="title-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="toc-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="labeled-blocks">
                <xsl:with-param name="names" select="'shortdesc'"/>
              </xsl:call-template>
            </t:group>
            <t:group>
              <xsl:call-template name="list-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="other-block-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="note-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="code-block-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="figure-rules"/>
              <xsl:call-template name="table-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="inline-element-rules"/>
            </t:group>
            <t:group>
              <xsl:call-template name="link-rules"/>
            </t:group>
            <t:group>
              <t:variable name="body"/>
            </t:group>
          </t:code-block>
        </t:let>
      </t:group>
    </xsl:variable>
    <xsl:apply-templates select="$group" mode="simplify"/>
  </xsl:template>

  <!-- ===== Variables ===== -->

  <!-- Colors and lists of fonts that the theme has in its own variables, such as brand-color-primary. -->
  <xsl:variable name="theme-variables" as="element(t:let)*">
    <xsl:for-each select="map:keys($theme)[matches(., '^[a-zA-Z][\w\-]*$')][not(matches(., $reserved-keys))]
                                          [$theme(.) instance of xs:string]">
      <xsl:sort select="."/>
      <xsl:variable name="value" select="$theme(.)" as="xs:string"/>
      <xsl:variable name="definition" as="element()?">
        <xsl:choose>
          <xsl:when test="matches($value, '^(#|rgb\(|cmyk\()') or map:contains($t:color-names, lower-case($value))">
            <xsl:apply-templates select="$value" mode="color"/>
          </xsl:when>
          <xsl:when test="contains($value, ',') and not(contains($value, '('))">
            <xsl:apply-templates select="$value" mode="font"/>
          </xsl:when>
        </xsl:choose>
      </xsl:variable>
      <xsl:if test="$definition[self::t:array or self::t:color[not(. = ('black', 'white'))]]">
        <t:let name="{.}">
          <xsl:sequence select="$definition"/>
        </t:let>
      </xsl:if>
    </xsl:for-each>
  </xsl:variable>

  <!-- Keys that are theme configuration, and not variables. -->
  <xsl:variable name="reserved-keys" as="xs:string"
                select="'^(style|page|header|footer|cover|body|index|blank|force|chapter|part|appendix|table|extends)(-|$)'"/>

  <!-- Replace values that are the same as the value of a variable with its name. -->
  <xsl:mode name="use-variables" on-no-match="shallow-copy"/>

  <xsl:template match="t:color[. = $theme-variables/t:color] | t:array[some $array in $theme-variables/t:array
                                                                     satisfies deep-equal($array, .)]"
                mode="use-variables">
    <t:variable name="{$theme-variables[deep-equal(*, current())][1]/@name}"/>
  </xsl:template>

  <!-- ===== Template ===== -->

  <xsl:variable name="starts-on-odd-page" as="xs:boolean"
                select="$theme ?force-page-count = 'even' or $has-mirrored-margins"/>

  <xsl:template name="document-template" as="element(t:group)">
    <t:group>
      <t:let name="document-template">
        <tpl:document-template method="with" break="true">
          <t:arg name="theme">
            <t:variable name="theme"/>
          </t:arg>
          <xsl:if test="$has-cover-styles or $has-title-font">
            <t:arg name="title-page">
              <t:variable name="title-page"/>
            </t:arg>
          </xsl:if>
          <t:arg name="chapter-title">
            <xsl:call-template name="chapter-label">
              <xsl:with-param name="numbered" as="element()">
                <t:content>
                  <t:field name="label">
                    <t:variable name="it"/>
                  </t:field>
                  <xsl:text> </xsl:text>
                  <t:field name="title">
                    <t:variable name="it"/>
                  </t:field>
                </t:content>
              </xsl:with-param>
              <xsl:with-param name="unnumbered" as="element()">
                <t:field name="title">
                  <t:variable name="it"/>
                </t:field>
              </xsl:with-param>
              <xsl:with-param name="default" as="element()">
                <tpl:chapter-title>
                  <t:variable name="it"/>
                </tpl:chapter-title>
              </xsl:with-param>
            </xsl:call-template>
          </t:arg>
          <t:arg name="chapter-prefix">
            <xsl:call-template name="chapter-label">
              <xsl:with-param name="numbered" as="element()">
                <t:content>
                  <t:field name="label">
                    <t:variable name="it"/>
                  </t:field>
                  <xsl:text> </xsl:text>
                </t:content>
              </xsl:with-param>
              <xsl:with-param name="unnumbered" as="element()">
                <t:literal>none</t:literal>
              </xsl:with-param>
              <xsl:with-param name="default" as="element()">
                <tpl:chapter-prefix>
                  <t:variable name="it"/>
                </tpl:chapter-prefix>
              </xsl:with-param>
            </xsl:call-template>
          </t:arg>
          <xsl:if test="$starts-on-odd-page">
            <t:arg name="chapter-start">
              <t:string>odd</t:string>
            </t:arg>
          </xsl:if>
          <xsl:if test="$theme ?force-page-count = 'even'">
            <t:arg name="separate-pages">
              <t:literal>true</t:literal>
            </t:arg>
          </xsl:if>
          <xsl:if test="($theme ?style-fig-caption-number, $theme ?style-table-caption-number) = 'chapter'">
            <t:arg name="restart-figures">
              <t:literal>true</t:literal>
            </t:arg>
          </xsl:if>
          <t:arg name="code-font">
            <xsl:sequence select="$code-font"/>
          </t:arg>
          <t:arg name="code-block-font">
            <xsl:sequence select="$code-block-font"/>
          </t:arg>
        </tpl:document-template>
      </t:let>
    </t:group>
  </xsl:template>

  <xsl:template name="other-functions" as="element(t:group)">
    <t:group>
      <xsl:for-each select="$theme ?style-menucascade-separator-content">
        <t:let name="menu-separator">
          <t:params/>
          <xsl:call-template name="content">
            <xsl:with-param name="content" select="."/>
          </xsl:call-template>
        </t:let>
      </xsl:for-each>
      <xsl:if test="$theme ?style-link-link-page-number = false()">
        <t:let name="page-reference">
          <t:params>
            <t:param name="args" spread="true"/>
          </t:params>
          <t:literal>none</t:literal>
        </t:let>
      </xsl:if>
      <xsl:for-each select="$theme ?index-column-count">
        <t:let name="index-list">
          <tpl:index-list method="with">
            <t:arg name="columns">
              <t:literal>{.}</t:literal>
            </t:arg>
          </tpl:index-list>
        </t:let>
      </xsl:for-each>
    </t:group>
  </xsl:template>

</xsl:stylesheet>
