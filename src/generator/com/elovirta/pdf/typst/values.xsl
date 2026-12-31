<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:t="http://com.elovirta.pdf/typst"
                exclude-result-prefixes="xs map t"
                expand-text="yes">

  <!--
    Conversion of property values to Typst code.

    A length is a map from units to numbers, such as map{'mm': 20, 'pt': 50} for "20mm + 50pt", because the size of
    relative units is not known here. The unit of plain numbers is ''. A style is a map from property names to values.
  -->

  <xsl:import href="colors.xsl"/>

  <!-- Units that Typst doesn't have, in points. -->
  <xsl:variable name="t:converted-units" as="map(*)" select="map{ 'px': 0.75, 'pc': 12.0 }"/>
  <xsl:variable name="t:units" as="xs:string+" select="'mm', 'cm', 'in', 'pt', 'em', '%', ''"/>

  <xsl:variable name="t:zero" as="map(*)" select="map{}"/>

  <!-- Functions for strings and calls -->

  <xsl:function name="t:string" as="xs:string">
    <xsl:param name="value" as="xs:string"/>
    <xsl:sequence select="'&quot;' || replace(replace($value, '\\', '\\\\'), '&quot;', '\\&quot;') || '&quot;'"/>
  </xsl:function>

  <!-- Dictionary from "key: value" strings. -->
  <xsl:function name="t:dictionary" as="xs:string">
    <xsl:param name="entries" as="xs:string*"/>
    <xsl:sequence select="if (empty($entries)) then '(:)' else '(' || string-join($entries, ', ') || ')'"/>
  </xsl:function>

  <xsl:function name="t:array" as="xs:string">
    <xsl:param name="items" as="xs:string*"/>
    <xsl:sequence select="'(' || string-join($items, ', ') || (if (count($items) eq 1) then ',' else '') || ')'"/>
  </xsl:function>

  <!-- Lengths -->

  <!-- Parses a length or an expression, such as "2 * 1em". The result is empty if it isn't a length. -->
  <xsl:function name="t:parse-length" as="map(*)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:variable name="tokens" as="xs:string*">
      <xsl:analyze-string select="string($value)" regex="\d*\.?\d+(%|[a-z]+)?|from-parent\([a-z-]+\)|div|[\-+*/()]">
        <xsl:matching-substring>
          <xsl:sequence select="."/>
        </xsl:matching-substring>
        <xsl:non-matching-substring>
          <xsl:sequence select=".[normalize-space()]"/>
        </xsl:non-matching-substring>
      </xsl:analyze-string>
    </xsl:variable>
    <xsl:variable name="result" select="t:parse-sum($tokens)" as="map(*)?"/>
    <xsl:sequence select="$result[empty(?rest)] ?value"/>
  </xsl:function>

  <!-- The parse functions return a map of the value, and the rest of the tokens. -->
  <xsl:function name="t:parse-sum" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="first" select="t:parse-product($tokens)" as="map(*)?"/>
    <xsl:sequence select="$first ! t:continue-sum(.)"/>
  </xsl:function>

  <xsl:function name="t:continue-sum" as="map(*)?">
    <xsl:param name="left" as="map(*)"/>
    <xsl:variable name="operator" select="$left ?rest[1]" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$operator = ('+', '-')">
        <xsl:variable name="right" select="t:parse-product(tail($left ?rest))" as="map(*)?"/>
        <xsl:sequence select="$right ! t:continue-sum(map{
                                'value': t:add($left ?value, t:scale(.?value, if ($operator eq '-') then -1 else 1)),
                                'rest': .?rest
                              })"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$left"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:parse-product" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="first" select="t:parse-value($tokens)" as="map(*)?"/>
    <xsl:sequence select="$first ! t:continue-product(.)"/>
  </xsl:function>

  <xsl:function name="t:continue-product" as="map(*)?">
    <xsl:param name="left" as="map(*)"/>
    <xsl:variable name="operator" select="$left ?rest[1]" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$operator = ('*', '/', 'div')">
        <xsl:variable name="right" select="t:parse-value(tail($left ?rest))" as="map(*)?"/>
        <xsl:variable name="left-number" select="t:number($left ?value)" as="xs:decimal?"/>
        <xsl:variable name="right-number" select="$right ! t:number(.?value)" as="xs:decimal?"/>
        <xsl:variable name="value" as="map(*)?">
          <xsl:choose>
            <xsl:when test="$operator eq '*' and exists($right-number)">
              <xsl:sequence select="t:scale($left ?value, $right-number)"/>
            </xsl:when>
            <xsl:when test="$operator eq '*' and exists($left-number) and exists($right)">
              <xsl:sequence select="t:scale($right ?value, $left-number)"/>
            </xsl:when>
            <xsl:when test="$operator ne '*' and exists($right-number[. ne 0])">
              <xsl:sequence select="t:scale($left ?value, 1 div $right-number)"/>
            </xsl:when>
          </xsl:choose>
        </xsl:variable>
        <xsl:sequence select="$value ! t:continue-product(map{ 'value': ., 'rest': $right ?rest })"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$left"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:parse-value" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="token" select="head($tokens)" as="xs:string?"/>
    <xsl:variable name="rest" select="tail($tokens)" as="xs:string*"/>
    <xsl:choose>
      <xsl:when test="$token = ('-', '+')">
        <xsl:sequence select="t:parse-value($rest)
                              ! map{ 'value': t:scale(.?value, if ($token eq '-') then -1 else 1), 'rest': .?rest }"/>
      </xsl:when>
      <xsl:when test="$token eq '('">
        <xsl:sequence select="t:parse-sum($rest)[.?rest[1] = ')'] ! map{ 'value': .?value, 'rest': tail(.?rest) }"/>
      </xsl:when>
      <!-- The containing block already has the indentation of the parent. -->
      <xsl:when test="starts-with($token, 'from-parent(')">
        <xsl:sequence select="map{ 'value': $t:zero, 'rest': $rest }"/>
      </xsl:when>
      <xsl:when test="matches($token, '^[\d.]+')">
        <xsl:variable name="number" select="xs:decimal(replace($token, '[^\d.]', ''))" as="xs:decimal"/>
        <xsl:variable name="unit" select="replace($token, '[\d.]', '')" as="xs:string"/>
        <xsl:choose>
          <xsl:when test="map:contains($t:converted-units, $unit)">
            <xsl:sequence select="map{ 'value': map{ 'pt': $number * $t:converted-units($unit) }, 'rest': $rest }"/>
          </xsl:when>
          <xsl:when test="$unit = $t:units">
            <xsl:sequence select="map{ 'value': map{ $unit: $number }, 'rest': $rest }"/>
          </xsl:when>
        </xsl:choose>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <!-- Get the value of a length that has no unit. -->
  <xsl:function name="t:number" as="xs:decimal?">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="if (deep-equal(map:keys($length), '')) then $length('') else ()"/>
  </xsl:function>

  <xsl:function name="t:add" as="map(*)">
    <xsl:param name="a" as="map(*)"/>
    <xsl:param name="b" as="map(*)"/>
    <xsl:map>
      <xsl:for-each select="distinct-values((map:keys($a), map:keys($b)))">
        <xsl:map-entry key="." select="sum(($a(.), $b(.)))"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:function name="t:scale" as="map(*)">
    <xsl:param name="length" as="map(*)"/>
    <xsl:param name="factor" as="xs:decimal"/>
    <xsl:map>
      <xsl:for-each select="map:keys($length)">
        <xsl:map-entry key="." select="$length(.) * $factor"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:function name="t:subtract" as="map(*)">
    <xsl:param name="a" as="map(*)"/>
    <xsl:param name="b" as="map(*)"/>
    <xsl:sequence select="t:add($a, t:scale($b, -1))"/>
  </xsl:function>

  <xsl:function name="t:is-zero" as="xs:boolean">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="every $unit in map:keys($length) satisfies $length($unit) eq 0"/>
  </xsl:function>

  <xsl:function name="t:format-length" as="xs:string">
    <xsl:param name="length" as="map(*)"/>
    <xsl:variable name="terms" as="xs:string*">
      <xsl:for-each select="$t:units[. ne ''][map:contains($length, .)][$length(.) ne 0]">
        <xsl:variable name="number" select="round($length(.), 3)" as="xs:decimal"/>
        <xsl:sequence select="if (position() eq 1) then () else if ($number lt 0) then '-' else '+',
                              (if (position() eq 1) then $number else abs($number)) || ."/>
      </xsl:for-each>
    </xsl:variable>
    <xsl:sequence select="if (exists($terms)) then string-join($terms, ' ') else '0pt'"/>
  </xsl:function>

  <!-- Parses a length, with a warning if it isn't one. -->
  <xsl:function name="t:length-value" as="map(*)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:if test="exists($value) and not($value = ('auto', 'inherit'))">
      <xsl:variable name="length" select="t:parse-length($value)" as="map(*)?"/>
      <xsl:choose>
        <xsl:when test="exists($length) and (empty($length('')) or $length('') eq 0)">
          <xsl:sequence select="$length"/>
        </xsl:when>
        <xsl:otherwise>
          <xsl:message>Length '{$value}' is not supported</xsl:message>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:if>
  </xsl:function>

  <xsl:function name="t:length" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="t:length-value($value) ! t:format-length(.)"/>
  </xsl:function>

  <!-- Colors -->

  <xsl:function name="t:color" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:variable name="color" select="lower-case(normalize-space(string($value)))" as="xs:string"/>
    <xsl:choose>
      <xsl:when test="$color = ('', 'inherit', 'currentcolor', 'transparent')"/>
      <xsl:when test="$color = ('black', '#000', '#000000')">black</xsl:when>
      <xsl:when test="$color = ('white', '#fff', '#ffffff')">white</xsl:when>
      <xsl:when test="map:contains($t:color-names, $color)">rgb("{$t:color-names($color)}")</xsl:when>
      <xsl:when test="matches($color, '^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$')">rgb("{$color}")</xsl:when>
      <xsl:when test="matches($color, '^(rgb|cmyk)\([\d.,%\s]+\)$')">{$color}</xsl:when>
      <xsl:otherwise>
        <xsl:message>Color '{$value}' is not supported</xsl:message>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- Fonts -->

  <!-- Fonts for generic names. The Typst compiler includes Libertinus Serif and DejaVu Sans Mono. -->
  <xsl:variable name="t:generic-fonts" as="map(*)" select="map{
    'serif': 'Libertinus Serif',
    'sans-serif': ('Helvetica', 'Arial', 'Liberation Sans'),
    'sans': ('Helvetica', 'Arial', 'Liberation Sans'),
    'monospace': 'DejaVu Sans Mono',
    'monospaced': 'DejaVu Sans Mono'
    }"/>

  <xsl:function name="t:is-generic-monospace" as="xs:boolean">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="lower-case(normalize-space(string($value))) = ('monospace', 'monospaced')"/>
  </xsl:function>

  <xsl:function name="t:font" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:variable name="names" as="xs:string*"
                  select="tokenize(string($value), ',') ! replace(normalize-space(.), '^[''&quot;]|[''&quot;]$', '')"/>
    <xsl:variable name="fonts" as="xs:string*"
                  select="distinct-values($names[. and . ne 'inherit']
                                          ! (if (map:contains($t:generic-fonts, lower-case(.)))
                                             then $t:generic-fonts(lower-case(.))
                                             else .))"/>
    <xsl:sequence select="if (count($fonts) gt 1) then t:array($fonts ! t:string(.)) else $fonts ! t:string(.)"/>
  </xsl:function>

  <xsl:variable name="t:named-sizes" as="map(*)" select="map{
    'xx-small': '0.6em', 'x-small': '0.75em', 'small': '0.89em', 'medium': '1em', 'large': '1.2em', 'x-large': '1.5em',
    'xx-large': '2em', 'smaller': '0.83em', 'larger': '1.2em'
    }"/>

  <!--
    Font size.

    - $parent: Size of the text around the element, if relative sizes must be converted to it, because Typst has
      another default size for the element.
  -->
  <xsl:function name="t:font-size" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:param name="parent" as="map(*)?"/>
    <xsl:variable name="length" select="t:length-value(($t:named-sizes(string($value)), $value)[1])" as="map(*)?"/>
    <xsl:variable name="relative" select="$length ! t:percent-to-em(.)" as="map(*)?"/>
    <xsl:choose>
      <xsl:when test="exists($relative ?em) and exists($parent)">
        <xsl:sequence select="t:format-length(t:add(map:remove($relative, 'em'), t:scale($parent, $relative ?em)))"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$relative ! t:format-length(.)"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="t:percent-to-em" as="map(*)">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="if (map:contains($length, '%'))
                          then t:add(map:remove($length, '%'), map{ 'em': $length('%') div 100 })
                          else $length"/>
  </xsl:function>

  <!-- Styles -->

  <!-- Arguments of the text function. For $parent, see t:font-size. -->
  <xsl:function name="t:text-arguments" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="parent" as="map(*)?"/>
    <xsl:variable name="weight" select="string($style ?font-weight)" as="xs:string"/>
    <xsl:variable name="slant" select="string($style ?font-style)" as="xs:string"/>
    <xsl:sequence select="
      t:font($style ?font-family) ! ('font: ' || .),
      t:font-size($style ?font-size, $parent) ! ('size: ' || .),
      (if ($weight = ('bold', 'bolder')) then 'weight: &quot;bold&quot;'
       else if ($weight = ('normal', 'lighter')) then 'weight: &quot;regular&quot;'
       else if ($weight castable as xs:integer) then 'weight: ' || $weight
       else ()),
      (if ($slant = ('italic', 'oblique')) then 'style: &quot;' || $slant || '&quot;'
       else if ($slant = ('normal', 'backslant')) then 'style: &quot;normal&quot;'
       else ()),
      t:color($style ?color) ! ('fill: ' || .),
      $style ?letter-spacing[. ne 'normal'] ! t:length(.) ! ('tracking: ' || .),
      $style ?hyphenate ! ('hyphenate: ' || (string(.) eq 'true'))
      "/>
  </xsl:function>

  <xsl:function name="t:text-arguments" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="t:text-arguments($style, ())"/>
  </xsl:function>

  <!-- Functions that draw or change text, such as underline. -->
  <xsl:function name="t:text-functions" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      map{ 'underline': 'underline', 'line-through': 'strike', 'overline': 'overline' }(string($style ?text-decoration)),
      map{ 'uppercase': 'upper', 'lowercase': 'lower' }(string($style ?text-transform)),
      'smallcaps'[$style ?font-variant = 'small-caps']
      "/>
  </xsl:function>

  <xsl:function name="t:alignment" as="xs:string?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="map{ 'start': 'start', 'left': 'left', 'inside': 'start', 'center': 'center', 'end': 'end',
                               'right': 'right', 'outside': 'end' }(string($style ?text-align))"/>
  </xsl:function>

  <!-- Space between lines, which is the line height without the height of capital letters. -->
  <xsl:function name="t:leading" as="xs:string?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="value" select="$style ?line-height" as="item()?"/>
    <xsl:variable name="length" select="if ($value = 'normal') then map{ 'em': 1.2 } else $value ! t:parse-length(.)"
                  as="map(*)?"/>
    <xsl:variable name="line-height" as="map(*)?"
                  select="$length ! (if (exists(t:number(.))) then map{ 'em': t:number(.) } else t:percent-to-em(.))"/>
    <xsl:sequence select="$line-height ! t:format-length(t:subtract(., map{ 'em': 0.66 }))"/>
  </xsl:function>

  <xsl:variable name="t:sides" as="map(*)"
                select="map{ 'before': 'top', 'after': 'bottom', 'start': 'left', 'end': 'right' }"/>

  <!-- Merge values of the four sides: a value if all sides have the same, or else a dictionary. -->
  <xsl:function name="t:merge-sides" as="xs:string?">
    <xsl:param name="values" as="map(xs:string, xs:string)"/>
    <xsl:variable name="distinct" select="distinct-values(map:keys($values) ! $values(.))" as="xs:string*"/>
    <xsl:choose>
      <xsl:when test="empty($distinct)"/>
      <xsl:when test="count($distinct) eq 1 and map:size($values) eq 4">
        <xsl:sequence select="$distinct"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="t:dictionary(('before', 'after', 'start', 'end')[map:contains($values, .)]
                                           ! ($t:sides(.) || ': ' || $values(.)))"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- Stroke of the borders. The result is "none" if the style removes them, and empty if it doesn't set them. -->
  <xsl:function name="t:stroke" as="xs:string?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="styles" as="xs:string*"
                  select="map:keys($t:sides) ! $style('border-' || . || '-style')"/>
    <xsl:variable name="strokes" as="map(xs:string, xs:string)">
      <xsl:map>
        <xsl:for-each select="map:keys($t:sides)">
          <xsl:variable name="line" select="$style('border-' || . || '-style')" as="xs:string?"/>
          <xsl:if test="$line and not($line = ('none', 'hidden'))">
            <xsl:variable name="width" as="xs:string"
                          select="(t:length($style('border-' || . || '-width')), '1pt')[1]"/>
            <xsl:variable name="color" as="xs:string"
                          select="(t:color($style('border-' || . || '-color')), 'black')[1]"/>
            <xsl:map-entry key="." select="if ($line = ('dotted', 'dashed'))
                                           then '(paint: ' || $color || ', thickness: ' || $width || ', dash: '
                                                || t:string($line) || ')'
                                           else $width || ' + ' || $color"/>
          </xsl:if>
        </xsl:for-each>
      </xsl:map>
    </xsl:variable>
    <xsl:sequence select="if (map:size($strokes) gt 0) then t:merge-sides($strokes)
                          else if (exists($styles)) then 'none'
                          else ()"/>
  </xsl:function>

  <xsl:function name="t:padding" as="map(*)?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:sequence select="t:length-value(($style('padding-' || $side), $style ?padding)[1])"/>
  </xsl:function>

  <xsl:function name="t:inset" as="xs:string?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="paddings" as="map(xs:string, xs:string)">
      <xsl:map>
        <xsl:for-each select="map:keys($t:sides)">
          <xsl:variable name="padding" select="t:padding($style, .)" as="map(*)?"/>
          <xsl:if test="exists($padding)">
            <xsl:map-entry key="." select="t:format-length($padding)"/>
          </xsl:if>
        </xsl:for-each>
      </xsl:map>
    </xsl:variable>
    <xsl:sequence select="t:merge-sides($paddings)"/>
  </xsl:function>

  <!-- Space before or after a block. XSL-FO measures it from the line, and Typst from the letters. -->
  <xsl:function name="t:space" as="xs:string?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="t:length-value($value) ! (if (t:is-zero(.)) then 'leading' else t:format-length(.) || ' + leading')"/>
  </xsl:function>

  <xsl:function name="t:spacing-arguments" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="t:space($style ?space-before) ! ('above: ' || .),
                          t:space($style ?space-after) ! ('below: ' || .)"/>
  </xsl:function>

  <!-- Arguments of the block function for the background and the borders. -->
  <xsl:function name="t:box-arguments" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      (if ($style ?background-color = 'transparent') then 'fill: none'
       else t:color($style ?background-color) ! ('fill: ' || .)),
      t:stroke($style) ! ('stroke: ' || .),
      t:inset($style) ! ('inset: ' || .)
      "/>
  </xsl:function>

  <xsl:function name="t:block-arguments" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      t:spacing-arguments($style),
      t:box-arguments($style),
      'breakable: false'[$style ?keep-together = 'always'],
      'sticky: true'[$style ?keep-with-next = 'always']
      "/>
  </xsl:function>

</xsl:stylesheet>
