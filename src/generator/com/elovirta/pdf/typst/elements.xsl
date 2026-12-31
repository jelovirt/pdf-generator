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

  <!-- Phrases, code, links, figures, tables, and lists. -->

  <!-- Elements -->

  <!-- Elements that are code in the Typst document. -->
  <xsl:variable name="code-elements" as="xs:string+"
                select="'codeph', 'option', 'parmname', 'apiname', 'synph', 'kwd', 'oper', 'delim', 'sep', 'repsep',
                        'filepath', 'cmdname', 'msgnum', 'msgph', 'systemoutput', 'userinput', 'markupname', 'tt',
                        'xmlelement', 'xmlatt', 'textentity', 'parameterentity', 'numcharref', 'xmlnsname', 'xmlpi'"/>

  <!-- Other elements that have a label, with the look that they have without a theme. -->
  <xsl:variable name="inline-elements" as="element(style)+">
    <style name="uicontrol" font-weight="bold"/>
    <style name="wintitle" font-weight="bold"/>
    <style name="shortcut" text-decoration="underline"/>
    <style name="varname" font-style="italic"/>
    <style name="var" font-style="italic"/>
    <style name="term" font-style="italic"/>
    <style name="cite" font-style="italic"/>
    <style name="u" text-decoration="underline"/>
    <style name="line-through" text-decoration="line-through"/>
    <style name="overline" text-decoration="overline"/>
  </xsl:variable>

  <!-- Elements that are Typst elements in the document, with their default look and a selector. -->
  <xsl:variable name="highlighting-elements" as="element(style)+">
    <style name="b" font-weight="bold">
      <t:variable name="strong"/>
    </style>
    <style name="i" font-style="italic">
      <t:variable name="emph"/>
    </style>
    <style name="sup">
      <t:variable name="super"/>
    </style>
    <style name="sub">
      <t:variable name="sub"/>
    </style>
  </xsl:variable>

  <!-- Typst makes code smaller than the text around it, 0.8em, so relative sizes must be larger. -->
  <xsl:variable name="code-parent-size" select="map{ 'em': 1.25 }" as="map(*)"/>

  <xsl:variable name="code-font" as="element()?">
    <xsl:apply-templates select="t:style('codeph')/@font-family[not(t:is-generic-monospace(.))]" mode="font"/>
  </xsl:variable>
  <xsl:variable name="code-block-font" as="element()?">
    <xsl:apply-templates select="t:style('codeblock')/@font-family[not(t:is-generic-monospace(.))]" mode="font"/>
  </xsl:variable>

  <xsl:template name="inline-element-rules" as="element(t:show)*">
    <xsl:apply-templates select="$inline-elements" mode="element-rules"/>
    <xsl:for-each select="$code-elements">
      <xsl:apply-templates select="t:style(.)" mode="code-rules">
        <xsl:with-param name="selector" as="element(t:selector)">
          <t:selector>
            <t:label name="dita:{.}"/>
          </t:selector>
        </xsl:with-param>
      </xsl:apply-templates>
    </xsl:for-each>
    <xsl:apply-templates select="$highlighting-elements" mode="element-rules"/>
  </xsl:template>

  <!-- Rules for an element, without the properties that are the same as its default look. -->
  <xsl:template match="style" mode="element-rules" as="element(t:show)*">
    <xsl:variable name="default" select="@* except @name" as="attribute()?"/>
    <xsl:variable name="style" as="element(style)">
      <style>
        <xsl:sequence select="t:style(@name)/@*[not(deep-equal(., $default))]"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="inline-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <xsl:sequence select="*"/>
          <xsl:on-empty>
            <t:label name="dita:{@name}"/>
          </xsl:on-empty>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <!-- Typst sets the size of superscripts and subscripts. -->
  <xsl:template match="style[@name = ('sup', 'sub')]" mode="element-rules" as="element(t:show)*">
    <xsl:variable name="style" as="element(style)">
      <style>
        <xsl:sequence select="t:style(@name)/(@* except @font-size)"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="inline-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <xsl:sequence select="*"/>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <!-- Rules for code in a line. The font and the size are for the raw element inside the labeled element. -->
  <xsl:template match="style" mode="code-rules" as="element(t:show)*">
    <xsl:param name="selector" as="element(t:selector)"/>
    <xsl:variable name="font" as="element()?">
      <xsl:apply-templates select="@font-family[not(t:is-generic-monospace(.))]" mode="font"/>
    </xsl:variable>
    <xsl:variable name="text-style" as="element(style)">
      <style>
        <xsl:sequence select="@* except (@font-family, @font-size)"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$text-style" mode="inline-rules">
      <xsl:with-param name="selector" select="$selector"/>
    </xsl:apply-templates>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:function>
        <t:params>
          <t:param name="it"/>
        </t:params>
        <t:code-block inline="true">
          <t:show>
            <t:selector>
              <t:variable name="raw"/>
            </t:selector>
            <t:set>
              <std:text>
                <t:arg name="font">
                  <xsl:sequence select="$font[not(deep-equal(., $code-font))]"/>
                </t:arg>
                <xsl:apply-templates select="@font-size" mode="text">
                  <xsl:with-param name="parent-size" select="$code-parent-size" tunnel="yes"/>
                </xsl:apply-templates>
              </std:text>
            </t:set>
          </t:show>
          <t:variable name="it"/>
        </t:code-block>
      </t:function>
    </t:show>
  </xsl:template>

  <xsl:template name="code-block-rules" as="element(t:show)*">
    <xsl:for-each select="'codeblock', 'pre', 'screen', 'msgblock'">
      <xsl:variable name="style" select="t:style(.)" as="element(style)"/>
      <xsl:variable name="font" as="element()?">
        <xsl:apply-templates select="$style/@font-family[not(t:is-generic-monospace(.))]" mode="font"/>
      </xsl:variable>
      <xsl:variable name="has-code-font" as="xs:boolean"
                    select="empty($font) or deep-equal($font, ($code-block-font, $code-font)[1])"/>
      <xsl:variable name="block-style" as="element(style)">
        <style>
          <xsl:sequence select="$style/(@* except @font-family[$has-code-font])"/>
        </style>
      </xsl:variable>
      <xsl:apply-templates select="$block-style" mode="block-rules">
        <xsl:with-param name="selector" as="element(t:selector)">
          <t:selector>
            <t:label name="dita:{.}"/>
          </t:selector>
        </xsl:with-param>
        <xsl:with-param name="parent-size" select="$code-parent-size" tunnel="yes"/>
      </xsl:apply-templates>
    </xsl:for-each>
    <xsl:variable name="line-number" as="element(style)">
      <style>
        <xsl:sequence select="t:style('codeblock.line-number')/(@* except @font-size)"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$line-number" mode="inline-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <t:label name="dita:line-number"/>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <xsl:template name="other-block-rules" as="element(t:show)*">
    <xsl:call-template name="labeled-blocks">
      <xsl:with-param name="names" select="'dl', 'parml'"/>
    </xsl:call-template>
    <xsl:apply-templates select="t:style('lq')" mode="block-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <std:quote method="where">
            <t:arg name="block">
              <t:literal>true</t:literal>
            </t:arg>
          </std:quote>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <t:show>
      <t:selector>
        <t:field name="entry">
          <t:variable name="footnote"/>
        </t:field>
      </t:selector>
      <t:set>
        <std:text>
          <xsl:apply-templates select="t:style('fn')" mode="text"/>
        </std:text>
      </t:set>
    </t:show>
  </xsl:template>

  <!-- Links -->

  <xsl:template name="link-rules" as="element(t:show)*">
    <xsl:variable name="link" select="t:style('link')" as="element(style)"/>
    <xsl:variable name="external" select="t:style('link-external')" as="element(style)"/>
    <xsl:variable name="link-text" as="element(style)">
      <style>
        <xsl:sequence select="$link/(@* except (@text-decoration, @text-transform, @font-variant))"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$link-text" mode="inline-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <t:variable name="link"/>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:if test="exists(t:text-functions($link))">
      <!-- Links in the table of contents have a location. -->
      <xsl:call-template name="conditional-link-rule">
        <xsl:with-param name="test" as="element()">
          <op:eq>
            <std:type>
              <t:field name="dest">
                <t:variable name="it"/>
              </t:field>
            </std:type>
            <t:variable name="location"/>
          </op:eq>
        </xsl:with-param>
        <xsl:with-param name="else" as="element()">
          <xsl:apply-templates select="$link" mode="drawn">
            <xsl:with-param name="expression" as="element()">
              <t:variable name="it"/>
            </xsl:with-param>
          </xsl:apply-templates>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:if>
    <xsl:apply-templates select="$link" mode="inline-rules">
      <xsl:with-param name="selector" as="element(t:selector)">
        <t:selector>
          <t:variable name="ref"/>
        </t:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:if test="exists($external/@*)">
      <xsl:call-template name="conditional-link-rule">
        <xsl:with-param name="test" as="element()">
          <op:eq>
            <std:type>
              <t:field name="dest">
                <t:variable name="it"/>
              </t:field>
            </std:type>
            <t:variable name="str"/>
          </op:eq>
        </xsl:with-param>
        <xsl:with-param name="then" as="element()">
          <xsl:apply-templates select="$external" mode="styled">
            <xsl:with-param name="expression" as="element()">
              <t:variable name="it"/>
            </xsl:with-param>
          </xsl:apply-templates>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:if>
    <xsl:if test="$theme ?style-link-link-url = true()">
      <xsl:call-template name="conditional-link-rule">
        <xsl:with-param name="test" as="element()">
          <op:and>
            <op:eq>
              <std:type>
                <t:field name="dest">
                  <t:variable name="it"/>
                </t:field>
              </std:type>
              <t:variable name="str"/>
            </op:eq>
            <op:ne>
              <t:field name="body">
                <t:variable name="it"/>
              </t:field>
              <t:content>
                <t:field name="dest">
                  <t:variable name="it"/>
                </t:field>
              </t:content>
            </op:ne>
          </op:and>
        </xsl:with-param>
        <xsl:with-param name="then" as="element()">
          <t:content>
            <t:variable name="it"/>
            <xsl:text> (</xsl:text>
            <t:field name="dest">
              <t:variable name="it"/>
            </t:field>
            <xsl:text>)</xsl:text>
          </t:content>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:if>
  </xsl:template>

  <!-- Show rule that changes only some links. The default is to not change a link. -->
  <xsl:template name="conditional-link-rule" as="element(t:show)">
    <xsl:param name="test" as="element()"/>
    <xsl:param name="then" as="element()">
      <t:variable name="it"/>
    </xsl:param>
    <xsl:param name="else" as="element()">
      <t:variable name="it"/>
    </xsl:param>
    <t:show>
      <t:selector>
        <t:variable name="link"/>
      </t:selector>
      <t:function>
        <t:params>
          <t:param name="it"/>
        </t:params>
        <t:if inline="true">
          <t:test>
            <xsl:sequence select="$test"/>
          </t:test>
          <t:then>
            <xsl:sequence select="$then"/>
          </t:then>
          <t:else>
            <xsl:sequence select="$else"/>
          </t:else>
        </t:if>
      </t:function>
    </t:show>
  </xsl:template>

  <!-- Figures and tables -->

  <!-- Rules for figures. A figure can contain other blocks, so its background and borders are not in a set rule. -->
  <xsl:template name="figure-rules" as="element(t:show)*">
    <xsl:variable name="style" select="t:style('fig')" as="element(style)"/>
    <xsl:variable name="selector" as="element(t:selector)">
      <t:selector>
        <std:figure method="where">
          <t:arg name="kind">
            <t:variable name="image"/>
          </t:arg>
        </std:figure>
      </t:selector>
    </xsl:variable>
    <xsl:variable name="box" as="element(t:arg)*">
      <xsl:apply-templates select="$style" mode="box"/>
    </xsl:variable>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:text>
          <xsl:apply-templates select="$style" mode="text"/>
        </std:text>
      </t:set>
    </t:show>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:align>
          <xsl:apply-templates select="$style/@text-align" mode="alignment"/>
        </std:align>
      </t:set>
    </t:show>
    <t:show>
      <xsl:sequence select="$selector"/>
      <t:set>
        <std:block>
          <xsl:apply-templates select="$style" mode="spacing"/>
        </std:block>
      </t:set>
    </t:show>
    <xsl:if test="exists($box[not(@name = 'stroke' and t:literal)])">
      <t:show>
        <xsl:sequence select="$selector"/>
        <t:function>
          <t:params>
            <t:param name="it"/>
          </t:params>
          <std:block>
            <t:arg name="width">
              <t:length>100%</t:length>
            </t:arg>
            <xsl:sequence select="$box[not(@name = 'stroke' and t:literal)]"/>
            <t:variable name="it"/>
          </std:block>
        </t:function>
      </t:show>
    </xsl:if>
    <xsl:call-template name="caption-rules">
      <xsl:with-param name="name" select="'fig'"/>
      <xsl:with-param name="kind" select="'image'"/>
    </xsl:call-template>
  </xsl:template>

  <xsl:template name="table-rules" as="element()*">
    <xsl:variable name="style" select="t:style('table')" as="element(style)"/>
    <xsl:variable name="entry" select="t:style('table-entry')" as="element(style)"/>
    <xsl:variable name="header" as="element(style)">
      <style>
        <xsl:sequence select="t:style('table-header')/(@* except @font-weight[. = 'bold'])"/>
      </style>
    </xsl:variable>
    <t:show>
      <t:selector>
        <t:variable name="table"/>
      </t:selector>
      <t:set>
        <std:text>
          <xsl:apply-templates select="$style" mode="text"/>
        </std:text>
      </t:set>
    </t:show>
    <xsl:for-each select="t:leading($style)">
      <t:show>
        <t:selector>
          <t:variable name="table"/>
        </t:selector>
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
      <t:selector>
        <std:figure method="where">
          <t:arg name="kind">
            <t:variable name="table"/>
          </t:arg>
        </std:figure>
      </t:selector>
      <t:set>
        <std:block>
          <xsl:apply-templates select="$style" mode="spacing"/>
        </std:block>
      </t:set>
    </t:show>
    <t:set>
      <std:table>
        <t:arg name="inset">
          <xsl:apply-templates select="$entry" mode="inset"/>
        </t:arg>
      </std:table>
    </t:set>
    <t:show>
      <t:selector>
        <t:field name="cell">
          <t:variable name="table"/>
        </t:field>
      </t:selector>
      <t:set>
        <std:text>
          <xsl:apply-templates select="$entry" mode="text"/>
        </std:text>
      </t:set>
    </t:show>
    <t:show>
      <t:selector>
        <t:label name="dita:table-header"/>
      </t:selector>
      <t:set>
        <std:text>
          <xsl:apply-templates select="$header" mode="text"/>
        </std:text>
      </t:set>
    </t:show>
    <xsl:call-template name="caption-rules">
      <xsl:with-param name="name" select="'table'"/>
      <xsl:with-param name="kind" select="'table'"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Rules for the captions and the numbers of figures or tables. -->
  <xsl:template name="caption-rules" as="element(t:show)*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:variable name="number" select="$theme('style-' || $name || '-caption-number')" as="xs:string?"/>
    <xsl:variable name="figure" as="element(t:selector)">
      <t:selector>
        <std:figure method="where">
          <t:arg name="kind">
            <t:variable name="{$kind}"/>
          </t:arg>
        </std:figure>
      </t:selector>
    </xsl:variable>
    <xsl:variable name="caption" as="element(t:selector)">
      <t:selector>
        <std:caption method="where">
          <t:arg name="kind">
            <t:variable name="{$kind}"/>
          </t:arg>
        </std:caption>
      </t:selector>
    </xsl:variable>
    <xsl:apply-templates select="t:style($name || '-caption')" mode="block-rules">
      <xsl:with-param name="selector" select="$caption"/>
    </xsl:apply-templates>
    <xsl:for-each select="$theme('style-' || $name || '-caption-position')">
      <t:show>
        <xsl:sequence select="$figure"/>
        <t:set>
          <std:caption>
            <t:arg name="position">
              <t:variable name="{if (. = ('before', 'top')) then 'top' else 'bottom'}"/>
            </t:arg>
          </std:caption>
        </t:set>
      </t:show>
    </xsl:for-each>
    <xsl:choose>
      <xsl:when test="$number = 'chapter'">
        <t:show>
          <xsl:sequence select="$figure"/>
          <t:set>
            <std:figure>
              <t:arg name="numbering">
                <t:variable name="chapter-figure-number"/>
              </t:arg>
            </std:figure>
          </t:set>
        </t:show>
      </xsl:when>
      <xsl:when test="$number = 'none'">
        <t:show>
          <xsl:sequence select="$caption"/>
          <t:function>
            <t:params>
              <t:param name="it"/>
            </t:params>
            <t:field name="body">
              <t:variable name="it"/>
            </t:field>
          </t:function>
        </t:show>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="table-function" as="element(t:group)">
    <xsl:variable name="border" as="element()?">
      <xsl:apply-templates select="t:style('table')" mode="stroke"/>
    </xsl:variable>
    <t:group>
      <t:let name="dita-table">
        <tpl:dita-table method="with">
          <t:arg name="header-fill">
            <xsl:apply-templates select="t:style('table-header')/@background-color" mode="color"/>
          </t:arg>
          <t:arg name="border">
            <xsl:sequence select="$border[not(self::t:literal or t:entry[1]/@key = 'top')]"/>
          </t:arg>
        </tpl:dita-table>
      </t:let>
    </t:group>
  </xsl:template>

  <!-- Lists -->

  <xsl:template name="list-rules" as="element(t:set)*">
    <xsl:variable name="label" select="t:style('li-label')" as="element(style)"/>
    <xsl:variable name="label-arguments" as="element(t:arg)*">
      <xsl:apply-templates select="$label" mode="text"/>
    </xsl:variable>
    <xsl:variable name="spacing" as="element(t:arg)">
      <t:arg name="spacing">
        <xsl:apply-templates select="t:style('li')/(@space-before, @space-after)[1]" mode="space"/>
      </t:arg>
    </xsl:variable>
    <!-- Bullets and formats of the levels that the theme doesn't set are from base.typ. -->
    <xsl:variable name="bullets" as="xs:string+"
                  select="for-each-pair(1 to 4, ('•', '‣', '–', '•'),
                                        function($level, $default) { string(($theme('style-ul-ul-' || $level), $default)[1]) })"/>
    <xsl:variable name="formats" as="array(xs:string)+"
                  select="for-each-pair(1 to 4, ('1', 'a', 'i', '1'), function($level, $default) {
                            [ string($theme('style-ol-ol-before-' || $level)),
                              string(($theme('style-ol-ol-' || $level), $default)[1]),
                              replace(string(($theme('style-ol-ol-after-' || $level), '.')[1]), '\s+$', '') ]
                          })"/>
    <xsl:variable name="has-bullets" as="xs:boolean"
                  select="exists((1 to 4) ! $theme('style-ul-ul-' || .))"/>
    <xsl:variable name="has-formats" as="xs:boolean"
                  select="some $key in map:keys($theme) satisfies matches($key, '^style-ol-ol-')"/>
    <!-- In a pattern, a letter before or after the number would be another number. -->
    <xsl:variable name="is-pattern" as="xs:boolean"
                  select="every $format in $formats satisfies not(matches($format(1) || $format(3), '[1aAiI*]'))"/>
    <t:set>
      <std:list>
        <xsl:sequence select="$spacing"/>
      </std:list>
    </t:set>
    <t:set>
      <std:enum>
        <xsl:sequence select="$spacing"/>
      </std:enum>
    </t:set>
    <xsl:if test="$has-bullets or exists($label-arguments)">
      <xsl:variable name="markers" as="element(t:array)">
        <t:array>
          <xsl:for-each select="$bullets">
            <t:content>{replace(., '([\[\]\\#*_`$&lt;&gt;@=~\-+/])', '\\$1')}</t:content>
          </xsl:for-each>
        </t:array>
      </xsl:variable>
      <t:set>
        <std:list>
          <t:arg name="marker">
            <xsl:choose>
              <xsl:when test="exists($label-arguments)">
                <t:method name="map">
                  <xsl:sequence select="$markers"/>
                  <std:text method="with">
                    <xsl:sequence select="$label-arguments"/>
                  </std:text>
                </t:method>
              </xsl:when>
              <xsl:otherwise>
                <xsl:sequence select="$markers"/>
              </xsl:otherwise>
            </xsl:choose>
          </t:arg>
        </std:list>
      </t:set>
    </xsl:if>
    <xsl:choose>
      <xsl:when test="$has-formats and $is-pattern and empty($label-arguments)">
        <t:set>
          <std:enum>
            <t:arg name="numbering">
              <t:string>{string-join($formats?*)}</t:string>
            </t:arg>
          </std:enum>
        </t:set>
      </xsl:when>
      <xsl:when test="$has-formats or exists($label-arguments)">
        <t:set>
          <std:enum>
            <t:arg name="full">
              <t:literal>true</t:literal>
            </t:arg>
            <t:arg name="numbering">
              <t:function>
                <t:params>
                  <t:param name="numbers" spread="true"/>
                </t:params>
                <t:code-block>
                  <t:let name="formats">
                    <t:array>
                      <xsl:for-each select="$formats">
                        <t:array>
                          <xsl:for-each select="?*">
                            <t:string>{.}</t:string>
                          </xsl:for-each>
                        </t:array>
                      </xsl:for-each>
                    </t:array>
                  </t:let>
                  <t:let>
                    <t:pattern>
                      <t:variable name="before"/>
                      <t:variable name="format"/>
                      <t:variable name="after"/>
                    </t:pattern>
                    <t:method name="at">
                      <t:variable name="formats"/>
                      <std:calc.rem>
                        <op:subtract>
                          <t:method name="len">
                            <t:method name="pos">
                              <t:variable name="numbers"/>
                            </t:method>
                          </t:method>
                          <t:literal>1</t:literal>
                        </op:subtract>
                        <t:literal>4</t:literal>
                      </std:calc.rem>
                    </t:method>
                  </t:let>
                  <xsl:apply-templates select="$label" mode="styled">
                    <xsl:with-param name="expression" as="element()">
                      <op:add>
                        <op:add>
                          <t:variable name="before"/>
                          <std:numbering>
                            <t:variable name="format"/>
                            <t:method name="last">
                              <t:method name="pos">
                                <t:variable name="numbers"/>
                              </t:method>
                            </t:method>
                          </std:numbering>
                        </op:add>
                        <t:variable name="after"/>
                      </op:add>
                    </xsl:with-param>
                  </xsl:apply-templates>
                </t:code-block>
              </t:function>
            </t:arg>
          </std:enum>
        </t:set>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

</xsl:stylesheet>
