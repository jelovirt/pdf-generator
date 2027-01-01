<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:foundations="com.elovirta.typst.foundations"
                xmlns:model="com.elovirta.typst.model"
                xmlns:text="com.elovirta.typst.text"
                xmlns:layout="com.elovirta.typst.layout"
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
      <code:variable name="strong"/>
    </style>
    <style name="i" font-style="italic">
      <code:variable name="emph"/>
    </style>
    <style name="sup">
      <code:variable name="super"/>
    </style>
    <style name="sub">
      <code:variable name="sub"/>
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

  <xsl:template name="inline-element-rules" as="element(code:show)*">
    <xsl:apply-templates select="$inline-elements" mode="element-rules"/>
    <xsl:for-each select="$code-elements">
      <xsl:apply-templates select="t:style(.)" mode="code-rules">
        <xsl:with-param name="selector" as="element(code:selector)">
          <code:selector>
            <type:label>dita:{.}</type:label>
          </code:selector>
        </xsl:with-param>
      </xsl:apply-templates>
    </xsl:for-each>
    <xsl:apply-templates select="$highlighting-elements" mode="element-rules"/>
  </xsl:template>

  <!-- Rules for an element, without the properties that are the same as its default look. -->
  <xsl:template match="style" mode="element-rules" as="element(code:show)*">
    <xsl:variable name="default" select="@* except @name" as="attribute()?"/>
    <xsl:variable name="style" as="element(style)">
      <style>
        <xsl:sequence select="t:style(@name)/@*[not(deep-equal(., $default))]"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="inline-rules">
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <xsl:sequence select="*"/>
          <xsl:on-empty>
            <type:label>dita:{@name}</type:label>
          </xsl:on-empty>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <!-- Typst sets the size of superscripts and subscripts. -->
  <xsl:template match="style[@name = ('sup', 'sub')]" mode="element-rules" as="element(code:show)*">
    <xsl:variable name="style" as="element(style)">
      <style>
        <xsl:sequence select="t:style(@name)/(@* except @font-size)"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$style" mode="inline-rules">
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <xsl:sequence select="*"/>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <!-- Rules for code in a line. The font and the size are for the raw element inside the labeled element. -->
  <xsl:template match="style" mode="code-rules" as="element(code:show)*">
    <xsl:param name="selector" as="element(code:selector)"/>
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
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:function>
        <code:parameter name="it"/>
        <code:block inline="true">
          <code:show>
            <code:selector>
              <code:variable name="raw"/>
            </code:selector>
            <code:set>
              <text:text>
                <code:argument name="font">
                  <xsl:sequence select="$font[not(deep-equal(., $code-font))]"/>
                </code:argument>
                <xsl:apply-templates select="@font-size" mode="text">
                  <xsl:with-param name="parent-size" select="$code-parent-size" tunnel="yes"/>
                </xsl:apply-templates>
              </text:text>
            </code:set>
          </code:show>
          <code:variable name="it"/>
        </code:block>
      </code:function>
    </code:show>
  </xsl:template>

  <xsl:template name="code-block-rules" as="element(code:show)*">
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
        <xsl:with-param name="selector" as="element(code:selector)">
          <code:selector>
            <type:label>dita:{.}</type:label>
          </code:selector>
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
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <type:label>dita:line-number</type:label>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
  </xsl:template>

  <xsl:template name="other-block-rules" as="element(code:show)*">
    <xsl:call-template name="labeled-blocks">
      <xsl:with-param name="names" select="'dl', 'parml'"/>
    </xsl:call-template>
    <xsl:apply-templates select="t:style('lq')" mode="block-rules">
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <code:method name="where">
            <code:variable name="quote"/>
            <code:argument name="block">
              <type:bool>true</type:bool>
            </code:argument>
          </code:method>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <code:show>
      <code:selector>
        <code:field name="entry">
          <code:variable name="footnote"/>
        </code:field>
      </code:selector>
      <code:set>
        <text:text>
          <xsl:apply-templates select="t:style('fn')" mode="text"/>
        </text:text>
      </code:set>
    </code:show>
  </xsl:template>

  <!-- Links -->

  <xsl:template name="link-rules" as="element(code:show)*">
    <xsl:variable name="link" select="t:style('link')" as="element(style)"/>
    <xsl:variable name="external" select="t:style('link-external')" as="element(style)"/>
    <xsl:variable name="link-text" as="element(style)">
      <style>
        <xsl:sequence select="$link/(@* except (@text-decoration, @text-transform, @font-variant))"/>
      </style>
    </xsl:variable>
    <xsl:apply-templates select="$link-text" mode="inline-rules">
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <code:variable name="link"/>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:if test="exists(t:text-functions($link))">
      <!-- Links in the table of contents have a location. -->
      <xsl:call-template name="conditional-link-rule">
        <xsl:with-param name="test" as="element()">
          <op:eq>
            <foundations:type>
              <code:argument>
                <code:field name="dest">
                  <code:variable name="it"/>
                </code:field>
              </code:argument>
            </foundations:type>
            <code:variable name="location"/>
          </op:eq>
        </xsl:with-param>
        <xsl:with-param name="else" as="element()">
          <xsl:apply-templates select="$link" mode="drawn">
            <xsl:with-param name="expression" as="element()">
              <code:variable name="it"/>
            </xsl:with-param>
          </xsl:apply-templates>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:if>
    <xsl:apply-templates select="$link" mode="inline-rules">
      <xsl:with-param name="selector" as="element(code:selector)">
        <code:selector>
          <code:variable name="ref"/>
        </code:selector>
      </xsl:with-param>
    </xsl:apply-templates>
    <xsl:if test="exists($external/@*)">
      <xsl:call-template name="conditional-link-rule">
        <xsl:with-param name="test" as="element()">
          <op:eq>
            <foundations:type>
              <code:argument>
                <code:field name="dest">
                  <code:variable name="it"/>
                </code:field>
              </code:argument>
            </foundations:type>
            <code:variable name="str"/>
          </op:eq>
        </xsl:with-param>
        <xsl:with-param name="then" as="element()">
          <xsl:apply-templates select="$external" mode="styled">
            <xsl:with-param name="expression" as="element()">
              <code:variable name="it"/>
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
              <foundations:type>
                <code:argument>
                  <code:field name="dest">
                    <code:variable name="it"/>
                  </code:field>
                </code:argument>
              </foundations:type>
              <code:variable name="str"/>
            </op:eq>
            <op:ne>
              <code:field name="body">
                <code:variable name="it"/>
              </code:field>
              <type:content>
                <code:field name="dest">
                  <code:variable name="it"/>
                </code:field>
              </type:content>
            </op:ne>
          </op:and>
        </xsl:with-param>
        <xsl:with-param name="then" as="element()">
          <type:content>
            <code:variable name="it"/>
            <xsl:text> (</xsl:text>
            <code:field name="dest">
              <code:variable name="it"/>
            </code:field>
            <xsl:text>)</xsl:text>
          </type:content>
        </xsl:with-param>
      </xsl:call-template>
    </xsl:if>
  </xsl:template>

  <!-- Show rule that changes only some links. The default is to not change a link. -->
  <xsl:template name="conditional-link-rule" as="element(code:show)">
    <xsl:param name="test" as="element()"/>
    <xsl:param name="then" as="element()">
      <code:variable name="it"/>
    </xsl:param>
    <xsl:param name="else" as="element()">
      <code:variable name="it"/>
    </xsl:param>
    <code:show>
      <code:selector>
        <code:variable name="link"/>
      </code:selector>
      <code:function>
        <code:parameter name="it"/>
        <code:if inline="true">
          <code:test>
            <xsl:sequence select="$test"/>
          </code:test>
          <code:then>
            <xsl:sequence select="$then"/>
          </code:then>
          <code:else>
            <xsl:sequence select="$else"/>
          </code:else>
        </code:if>
      </code:function>
    </code:show>
  </xsl:template>

  <!-- Figures and tables -->

  <!-- Rules for figures. A figure can contain other blocks, so its background and borders are not in a set rule. -->
  <xsl:template name="figure-rules" as="element(code:show)*">
    <xsl:variable name="style" select="t:style('fig')" as="element(style)"/>
    <xsl:variable name="selector" as="element(code:selector)">
      <code:selector>
        <code:method name="where">
          <code:variable name="figure"/>
          <code:argument name="kind">
            <code:variable name="image"/>
          </code:argument>
        </code:method>
      </code:selector>
    </xsl:variable>
    <xsl:variable name="box" as="element(code:argument)*">
      <xsl:apply-templates select="$style" mode="box"/>
    </xsl:variable>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <text:text>
          <xsl:apply-templates select="$style" mode="text"/>
        </text:text>
      </code:set>
    </code:show>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <layout:align>
          <code:argument>
            <xsl:apply-templates select="$style/@text-align" mode="alignment"/>
          </code:argument>
        </layout:align>
      </code:set>
    </code:show>
    <code:show>
      <xsl:sequence select="$selector"/>
      <code:set>
        <layout:block>
          <xsl:apply-templates select="$style" mode="spacing"/>
        </layout:block>
      </code:set>
    </code:show>
    <xsl:if test="exists($box[not(@name = 'stroke' and type:none)])">
      <code:show>
        <xsl:sequence select="$selector"/>
        <code:function>
          <code:parameter name="it"/>
          <layout:block>
            <code:argument name="width">
              <type:ratio>100%</type:ratio>
            </code:argument>
            <xsl:sequence select="$box[not(@name = 'stroke' and type:none)]"/>
            <code:argument><code:variable name="it"/></code:argument>
          </layout:block>
        </code:function>
      </code:show>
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
    <code:show>
      <code:selector>
        <code:variable name="table"/>
      </code:selector>
      <code:set>
        <text:text>
          <xsl:apply-templates select="$style" mode="text"/>
        </text:text>
      </code:set>
    </code:show>
    <xsl:for-each select="t:leading($style)">
      <code:show>
        <code:selector>
          <code:variable name="table"/>
        </code:selector>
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
      <code:selector>
        <code:method name="where">
          <code:variable name="figure"/>
          <code:argument name="kind">
            <code:variable name="table"/>
          </code:argument>
        </code:method>
      </code:selector>
      <code:set>
        <layout:block>
          <xsl:apply-templates select="$style" mode="spacing"/>
        </layout:block>
      </code:set>
    </code:show>
    <code:set>
      <model:table>
        <code:argument name="inset">
          <xsl:apply-templates select="$entry" mode="inset"/>
        </code:argument>
      </model:table>
    </code:set>
    <code:show>
      <code:selector>
        <code:field name="cell">
          <code:variable name="table"/>
        </code:field>
      </code:selector>
      <code:set>
        <text:text>
          <xsl:apply-templates select="$entry" mode="text"/>
        </text:text>
      </code:set>
    </code:show>
    <code:show>
      <code:selector>
        <type:label>dita:table-header</type:label>
      </code:selector>
      <code:set>
        <text:text>
          <xsl:apply-templates select="$header" mode="text"/>
        </text:text>
      </code:set>
    </code:show>
    <xsl:call-template name="caption-rules">
      <xsl:with-param name="name" select="'table'"/>
      <xsl:with-param name="kind" select="'table'"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Rules for the captions and the numbers of figures or tables. -->
  <xsl:template name="caption-rules" as="element(code:show)*">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="kind" as="xs:string"/>
    <xsl:variable name="number" select="$theme('style-' || $name || '-caption-number')" as="xs:string?"/>
    <xsl:variable name="figure" as="element(code:selector)">
      <code:selector>
        <code:method name="where">
          <code:variable name="figure"/>
          <code:argument name="kind">
            <code:variable name="{$kind}"/>
          </code:argument>
        </code:method>
      </code:selector>
    </xsl:variable>
    <xsl:variable name="caption" as="element(code:selector)">
      <code:selector>
        <code:method name="where">
          <code:field name="caption"><code:variable name="figure"/></code:field>
          <code:argument name="kind">
            <code:variable name="{$kind}"/>
          </code:argument>
        </code:method>
      </code:selector>
    </xsl:variable>
    <xsl:apply-templates select="t:style($name || '-caption')" mode="block-rules">
      <xsl:with-param name="selector" select="$caption"/>
    </xsl:apply-templates>
    <xsl:for-each select="$theme('style-' || $name || '-caption-position')">
      <code:show>
        <xsl:sequence select="$figure"/>
        <code:set>
          <model:figure.caption>
            <code:argument name="position">
              <code:variable name="{if (. = ('before', 'top')) then 'top' else 'bottom'}"/>
            </code:argument>
          </model:figure.caption>
        </code:set>
      </code:show>
    </xsl:for-each>
    <xsl:choose>
      <xsl:when test="$number = 'chapter'">
        <code:show>
          <xsl:sequence select="$figure"/>
          <code:set>
            <model:figure>
              <code:argument name="numbering">
                <code:variable name="chapter-figure-number"/>
              </code:argument>
            </model:figure>
          </code:set>
        </code:show>
      </xsl:when>
      <xsl:when test="$number = 'none'">
        <code:show>
          <xsl:sequence select="$caption"/>
          <code:function>
            <code:parameter name="it"/>
            <code:field name="body">
              <code:variable name="it"/>
            </code:field>
          </code:function>
        </code:show>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="table-function" as="element(code:group)">
    <xsl:variable name="border" as="element()?">
      <xsl:apply-templates select="t:style('table')" mode="stroke"/>
    </xsl:variable>
    <code:group>
      <code:let name="dita-table">
        <code:method name="with">
          <code:variable name="dita-table"/>
          <code:argument name="header-fill">
            <xsl:apply-templates select="t:style('table-header')/@background-color" mode="color"/>
          </code:argument>
          <code:argument name="border">
            <xsl:sequence select="$border[not(self::type:none or type:pair[1]/@key = 'top')]"/>
          </code:argument>
        </code:method>
      </code:let>
    </code:group>
  </xsl:template>

  <!-- Lists -->

  <xsl:template name="list-rules" as="element(code:set)*">
    <xsl:variable name="label" select="t:style('li-label')" as="element(style)"/>
    <xsl:variable name="label-arguments" as="element(code:argument)*">
      <xsl:apply-templates select="$label" mode="text"/>
    </xsl:variable>
    <xsl:variable name="spacing" as="element(code:argument)">
      <code:argument name="spacing">
        <xsl:apply-templates select="t:style('li')/(@space-before, @space-after)[1]" mode="space"/>
      </code:argument>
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
    <code:set>
      <model:list>
        <xsl:sequence select="$spacing"/>
      </model:list>
    </code:set>
    <code:set>
      <model:enum>
        <xsl:sequence select="$spacing"/>
      </model:enum>
    </code:set>
    <xsl:if test="$has-bullets or exists($label-arguments)">
      <xsl:variable name="markers" as="element(type:array)">
        <type:array>
          <xsl:for-each select="$bullets">
            <type:content>{.}</type:content>
          </xsl:for-each>
        </type:array>
      </xsl:variable>
      <code:set>
        <model:list>
          <code:argument name="marker">
            <xsl:choose>
              <xsl:when test="exists($label-arguments)">
                <code:method name="map">
                  <xsl:sequence select="$markers"/>
                  <code:argument>
                    <code:method name="with">
                      <code:variable name="text"/>
                      <xsl:sequence select="$label-arguments"/>
                    </code:method>
                  </code:argument>
                </code:method>
              </xsl:when>
              <xsl:otherwise>
                <xsl:sequence select="$markers"/>
              </xsl:otherwise>
            </xsl:choose>
          </code:argument>
        </model:list>
      </code:set>
    </xsl:if>
    <xsl:choose>
      <xsl:when test="$has-formats and $is-pattern and empty($label-arguments)">
        <code:set>
          <model:enum>
            <code:argument name="numbering">
              <type:str>{string-join($formats?*)}</type:str>
            </code:argument>
          </model:enum>
        </code:set>
      </xsl:when>
      <xsl:when test="$has-formats or exists($label-arguments)">
        <code:set>
          <model:enum>
            <code:argument name="full">
              <type:bool>true</type:bool>
            </code:argument>
            <code:argument name="numbering">
              <code:function>
                <code:parameter name="numbers" spread="true"/>
                <code:block>
                  <code:let name="formats">
                    <type:array>
                      <xsl:for-each select="$formats">
                        <type:array>
                          <xsl:for-each select="?*">
                            <type:str>{.}</type:str>
                          </xsl:for-each>
                        </type:array>
                      </xsl:for-each>
                    </type:array>
                  </code:let>
                  <code:let>
                    <code:pattern>
                      <code:variable name="before"/>
                      <code:variable name="format"/>
                      <code:variable name="after"/>
                    </code:pattern>
                    <code:method name="at">
                      <code:variable name="formats"/>
                      <code:argument>
                        <foundations:calc.rem>
                          <code:argument>
                            <op:subtract>
                              <code:method name="len">
                                <code:method name="pos">
                                  <code:variable name="numbers"/>
                                </code:method>
                              </code:method>
                              <type:int>1</type:int>
                            </op:subtract>
                          </code:argument>
                          <code:argument><type:int>4</type:int></code:argument>
                        </foundations:calc.rem>
                      </code:argument>
                    </code:method>
                  </code:let>
                  <xsl:apply-templates select="$label" mode="styled">
                    <xsl:with-param name="expression" as="element()">
                      <op:add>
                        <op:add>
                          <code:variable name="before"/>
                          <model:numbering>
                            <code:argument><code:variable name="format"/></code:argument>
                            <code:argument>
                              <code:method name="last">
                                <code:method name="pos">
                                  <code:variable name="numbers"/>
                                </code:method>
                              </code:method>
                            </code:argument>
                          </model:numbering>
                        </op:add>
                        <code:variable name="after"/>
                      </op:add>
                    </xsl:with-param>
                  </xsl:apply-templates>
                </code:block>
              </code:function>
            </code:argument>
          </model:enum>
        </code:set>
      </xsl:when>
    </xsl:choose>
  </xsl:template>

</xsl:stylesheet>
