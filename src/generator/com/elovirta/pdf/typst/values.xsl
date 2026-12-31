<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:typ="com.elovirta.typst"
                exclude-result-prefixes="xs map"
                expand-text="yes">

  <!--
    Conversion of property values to the syntax tree of Typst code. For the elements, see ast2typ.xsl.

    A length is a map from units to numbers, such as map{'mm': 20, 'pt': 50} for "20mm + 50pt", because the size of
    relative units is not known here. The unit of plain numbers is ''. A style is a map from property names to values.
  -->

  <xsl:import href="colors.xsl"/>

  <!-- Units that Typst doesn't have, in points. -->
  <xsl:variable name="typ:converted-units" as="map(*)" select="map{ 'px': 0.75, 'pc': 12.0 }"/>
  <xsl:variable name="typ:units" as="xs:string+" select="'mm', 'cm', 'in', 'pt', 'em', '%', ''"/>

  <xsl:variable name="typ:zero" as="map(*)" select="map{}"/>

  <!-- Named argument, if it has a value. -->
  <xsl:function name="typ:arg" as="element(typ:arg)?">
    <xsl:param name="name" as="xs:string"/>
    <xsl:param name="value" as="element()?"/>
    <xsl:if test="exists($value)">
      <typ:arg name="{$name}">
        <xsl:sequence select="$value"/>
      </typ:arg>
    </xsl:if>
  </xsl:function>

  <xsl:function name="typ:string" as="element(typ:string)">
    <xsl:param name="value" as="xs:string"/>
    <typ:string>{$value}</typ:string>
  </xsl:function>

  <xsl:function name="typ:literal" as="element(typ:literal)">
    <xsl:param name="value" as="item()"/>
    <typ:literal>{$value}</typ:literal>
  </xsl:function>

  <xsl:function name="typ:variable" as="element(typ:variable)">
    <xsl:param name="name" as="xs:string"/>
    <typ:variable name="{$name}"/>
  </xsl:function>

  <xsl:function name="typ:dictionary" as="element(typ:dictionary)">
    <xsl:param name="entries" as="element(typ:arg)*"/>
    <typ:dictionary>
      <xsl:sequence select="$entries"/>
    </typ:dictionary>
  </xsl:function>

  <!-- Values joined with +, or the value if there is only one. -->
  <xsl:function name="typ:add-values" as="element()?">
    <xsl:param name="values" as="element()*"/>
    <xsl:choose>
      <xsl:when test="count($values) gt 1">
        <typ:add>
          <xsl:sequence select="$values"/>
        </typ:add>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$values"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- Lengths -->

  <!-- Parses a length or an expression, such as "2 * 1em". The result is empty if it isn't a length. -->
  <xsl:function name="typ:parse-length" as="map(*)?">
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
    <xsl:variable name="result" select="typ:parse-sum($tokens)" as="map(*)?"/>
    <xsl:sequence select="$result[empty(?rest)] ?value"/>
  </xsl:function>

  <!-- The parse functions return a map of the value, and the rest of the tokens. -->
  <xsl:function name="typ:parse-sum" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="first" select="typ:parse-product($tokens)" as="map(*)?"/>
    <xsl:sequence select="$first ! typ:continue-sum(.)"/>
  </xsl:function>

  <xsl:function name="typ:continue-sum" as="map(*)?">
    <xsl:param name="left" as="map(*)"/>
    <xsl:variable name="operator" select="$left ?rest[1]" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$operator = ('+', '-')">
        <xsl:variable name="right" select="typ:parse-product(tail($left ?rest))" as="map(*)?"/>
        <xsl:sequence select="$right ! typ:continue-sum(map{
                                'value': typ:add($left ?value, typ:scale(.?value, if ($operator eq '-') then -1 else 1)),
                                'rest': .?rest
                              })"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$left"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="typ:parse-product" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="first" select="typ:parse-value($tokens)" as="map(*)?"/>
    <xsl:sequence select="$first ! typ:continue-product(.)"/>
  </xsl:function>

  <xsl:function name="typ:continue-product" as="map(*)?">
    <xsl:param name="left" as="map(*)"/>
    <xsl:variable name="operator" select="$left ?rest[1]" as="xs:string?"/>
    <xsl:choose>
      <xsl:when test="$operator = ('*', '/', 'div')">
        <xsl:variable name="right" select="typ:parse-value(tail($left ?rest))" as="map(*)?"/>
        <xsl:variable name="left-number" select="typ:number($left ?value)" as="xs:decimal?"/>
        <xsl:variable name="right-number" select="$right ! typ:number(.?value)" as="xs:decimal?"/>
        <xsl:variable name="value" as="map(*)?">
          <xsl:choose>
            <xsl:when test="$operator eq '*' and exists($right-number)">
              <xsl:sequence select="typ:scale($left ?value, $right-number)"/>
            </xsl:when>
            <xsl:when test="$operator eq '*' and exists($left-number) and exists($right)">
              <xsl:sequence select="typ:scale($right ?value, $left-number)"/>
            </xsl:when>
            <xsl:when test="$operator ne '*' and exists($right-number[. ne 0])">
              <xsl:sequence select="typ:scale($left ?value, 1 div $right-number)"/>
            </xsl:when>
          </xsl:choose>
        </xsl:variable>
        <xsl:sequence select="$value ! typ:continue-product(map{ 'value': ., 'rest': $right ?rest })"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$left"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="typ:parse-value" as="map(*)?">
    <xsl:param name="tokens" as="xs:string*"/>
    <xsl:variable name="token" select="head($tokens)" as="xs:string?"/>
    <xsl:variable name="rest" select="tail($tokens)" as="xs:string*"/>
    <xsl:choose>
      <xsl:when test="$token = ('-', '+')">
        <xsl:sequence select="typ:parse-value($rest)
                              ! map{ 'value': typ:scale(.?value, if ($token eq '-') then -1 else 1), 'rest': .?rest }"/>
      </xsl:when>
      <xsl:when test="$token eq '('">
        <xsl:sequence select="typ:parse-sum($rest)[.?rest[1] = ')'] ! map{ 'value': .?value, 'rest': tail(.?rest) }"/>
      </xsl:when>
      <!-- The containing block already has the indentation of the parent. -->
      <xsl:when test="starts-with($token, 'from-parent(')">
        <xsl:sequence select="map{ 'value': $typ:zero, 'rest': $rest }"/>
      </xsl:when>
      <xsl:when test="matches($token, '^[\d.]+')">
        <xsl:variable name="number" select="xs:decimal(replace($token, '[^\d.]', ''))" as="xs:decimal"/>
        <xsl:variable name="unit" select="replace($token, '[\d.]', '')" as="xs:string"/>
        <xsl:choose>
          <xsl:when test="map:contains($typ:converted-units, $unit)">
            <xsl:sequence select="map{ 'value': map{ 'pt': $number * $typ:converted-units($unit) }, 'rest': $rest }"/>
          </xsl:when>
          <xsl:when test="$unit = $typ:units">
            <xsl:sequence select="map{ 'value': map{ $unit: $number }, 'rest': $rest }"/>
          </xsl:when>
        </xsl:choose>
      </xsl:when>
    </xsl:choose>
  </xsl:function>

  <!-- Get the value of a length that has no unit. -->
  <xsl:function name="typ:number" as="xs:decimal?">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="if (deep-equal(map:keys($length), '')) then $length('') else ()"/>
  </xsl:function>

  <xsl:function name="typ:add" as="map(*)">
    <xsl:param name="a" as="map(*)"/>
    <xsl:param name="b" as="map(*)"/>
    <xsl:map>
      <xsl:for-each select="distinct-values((map:keys($a), map:keys($b)))">
        <xsl:map-entry key="." select="sum(($a(.), $b(.)))"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:function name="typ:scale" as="map(*)">
    <xsl:param name="length" as="map(*)"/>
    <xsl:param name="factor" as="xs:decimal"/>
    <xsl:map>
      <xsl:for-each select="map:keys($length)">
        <xsl:map-entry key="." select="$length(.) * $factor"/>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xsl:function name="typ:subtract" as="map(*)">
    <xsl:param name="a" as="map(*)"/>
    <xsl:param name="b" as="map(*)"/>
    <xsl:sequence select="typ:add($a, typ:scale($b, -1))"/>
  </xsl:function>

  <xsl:function name="typ:is-zero" as="xs:boolean">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="every $unit in map:keys($length) satisfies $length($unit) eq 0"/>
  </xsl:function>

  <xsl:function name="typ:format-length" as="xs:string">
    <xsl:param name="length" as="map(*)"/>
    <xsl:variable name="terms" as="xs:string*">
      <xsl:for-each select="$typ:units[. ne ''][map:contains($length, .)][$length(.) ne 0]">
        <xsl:variable name="number" select="round($length(.), 3)" as="xs:decimal"/>
        <xsl:sequence select="if (position() eq 1) then () else if ($number lt 0) then '-' else '+',
                              (if (position() eq 1) then $number else abs($number)) || ."/>
      </xsl:for-each>
    </xsl:variable>
    <xsl:sequence select="if (exists($terms)) then string-join($terms, ' ') else '0pt'"/>
  </xsl:function>

  <!-- Parses a length, with a warning if it isn't one. -->
  <xsl:function name="typ:length-value" as="map(*)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:if test="exists($value) and not($value = ('auto', 'inherit'))">
      <xsl:variable name="length" select="typ:parse-length($value)" as="map(*)?"/>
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

  <xsl:function name="typ:to-length" as="element(typ:length)">
    <xsl:param name="length" as="map(*)"/>
    <typ:length>{typ:format-length($length)}</typ:length>
  </xsl:function>

  <xsl:function name="typ:length" as="element(typ:length)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="typ:length-value($value) ! typ:to-length(.)"/>
  </xsl:function>

  <!-- Colors -->

  <xsl:function name="typ:color" as="element(typ:color)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:variable name="color" select="lower-case(normalize-space(string($value)))" as="xs:string"/>
    <xsl:choose>
      <xsl:when test="$color = ('', 'inherit', 'currentcolor', 'transparent')"/>
      <xsl:when test="$color = ('black', '#000', '#000000')">
        <typ:color>black</typ:color>
      </xsl:when>
      <xsl:when test="$color = ('white', '#fff', '#ffffff')">
        <typ:color>white</typ:color>
      </xsl:when>
      <xsl:when test="map:contains($typ:color-names, $color)">
        <typ:color>{$typ:color-names($color)}</typ:color>
      </xsl:when>
      <xsl:when test="matches($color, '^(#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})|(rgb|cmyk)\([\d.,%\s]+\))$')">
        <typ:color>{$color}</typ:color>
      </xsl:when>
      <xsl:otherwise>
        <xsl:message>Color '{$value}' is not supported</xsl:message>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- Fonts -->

  <!-- Fonts for generic names. The Typst compiler includes Libertinus Serif and DejaVu Sans Mono. -->
  <xsl:variable name="typ:generic-fonts" as="map(*)" select="map{
    'serif': 'Libertinus Serif',
    'sans-serif': ('Helvetica', 'Arial', 'Liberation Sans'),
    'sans': ('Helvetica', 'Arial', 'Liberation Sans'),
    'monospace': 'DejaVu Sans Mono',
    'monospaced': 'DejaVu Sans Mono'
    }"/>

  <xsl:function name="typ:is-generic-monospace" as="xs:boolean">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="lower-case(normalize-space(string($value))) = ('monospace', 'monospaced')"/>
  </xsl:function>

  <!-- String, or an array if there are many fonts. -->
  <xsl:function name="typ:font" as="element()?">
    <xsl:param name="value" as="item()?"/>
    <xsl:variable name="names" as="xs:string*"
                  select="tokenize(string($value), ',') ! replace(normalize-space(.), '^[''&quot;]|[''&quot;]$', '')"/>
    <xsl:variable name="fonts" as="xs:string*"
                  select="distinct-values($names[. and . ne 'inherit']
                                          ! (if (map:contains($typ:generic-fonts, lower-case(.)))
                                             then $typ:generic-fonts(lower-case(.))
                                             else .))"/>
    <xsl:choose>
      <xsl:when test="count($fonts) gt 1">
        <typ:array>
          <xsl:sequence select="$fonts ! typ:string(.)"/>
        </typ:array>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$fonts ! typ:string(.)"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:variable name="typ:named-sizes" as="map(*)" select="map{
    'xx-small': '0.6em', 'x-small': '0.75em', 'small': '0.89em', 'medium': '1em', 'large': '1.2em', 'x-large': '1.5em',
    'xx-large': '2em', 'smaller': '0.83em', 'larger': '1.2em'
    }"/>

  <!--
    Font size.

    - $parent: Size of the text around the element, if relative sizes must be converted to it, because Typst has
      another default size for the element.
  -->
  <xsl:function name="typ:font-size" as="element(typ:length)?">
    <xsl:param name="value" as="item()?"/>
    <xsl:param name="parent" as="map(*)?"/>
    <xsl:variable name="length" select="typ:length-value(($typ:named-sizes(string($value)), $value)[1])" as="map(*)?"/>
    <xsl:variable name="relative" select="$length ! typ:percent-to-em(.)" as="map(*)?"/>
    <xsl:choose>
      <xsl:when test="exists($relative ?em) and exists($parent)">
        <xsl:sequence select="typ:to-length(typ:add(map:remove($relative, 'em'), typ:scale($parent, $relative ?em)))"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$relative ! typ:to-length(.)"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="typ:percent-to-em" as="map(*)">
    <xsl:param name="length" as="map(*)"/>
    <xsl:sequence select="if (map:contains($length, '%'))
                          then typ:add(map:remove($length, '%'), map{ 'em': $length('%') div 100 })
                          else $length"/>
  </xsl:function>

  <!-- Styles -->

  <!-- Arguments of the text function. For $parent, see typ:font-size. -->
  <xsl:function name="typ:text-arguments" as="element(typ:arg)*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="parent" as="map(*)?"/>
    <xsl:variable name="weight" select="string($style ?font-weight)" as="xs:string"/>
    <xsl:variable name="slant" select="string($style ?font-style)" as="xs:string"/>
    <xsl:sequence select="
      typ:arg('font', typ:font($style ?font-family)),
      typ:arg('size', typ:font-size($style ?font-size, $parent)),
      typ:arg('weight', if ($weight = ('bold', 'bolder')) then typ:string('bold')
                        else if ($weight = ('normal', 'lighter')) then typ:string('regular')
                        else if ($weight castable as xs:integer) then typ:literal($weight)
                        else ()),
      typ:arg('style', if ($slant = ('italic', 'oblique')) then typ:string($slant)
                       else if ($slant = ('normal', 'backslant')) then typ:string('normal')
                       else ()),
      typ:arg('fill', typ:color($style ?color)),
      typ:arg('tracking', $style ?letter-spacing[. ne 'normal'] ! typ:length(.)),
      typ:arg('hyphenate', $style ?hyphenate ! typ:literal(string(.) eq 'true'))
      "/>
  </xsl:function>

  <xsl:function name="typ:text-arguments" as="element(typ:arg)*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="typ:text-arguments($style, ())"/>
  </xsl:function>

  <!-- Names of functions that draw or change text, such as underline. -->
  <xsl:function name="typ:text-functions" as="xs:string*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      map{ 'underline': 'underline', 'line-through': 'strike', 'overline': 'overline' }(string($style ?text-decoration)),
      map{ 'uppercase': 'upper', 'lowercase': 'lower' }(string($style ?text-transform)),
      'smallcaps'[$style ?font-variant = 'small-caps']
      "/>
  </xsl:function>

  <xsl:function name="typ:alignment" as="element(typ:variable)?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="map{ 'start': 'start', 'left': 'left', 'inside': 'start', 'center': 'center', 'end': 'end',
                               'right': 'right', 'outside': 'end' }(string($style ?text-align)) ! typ:variable(.)"/>
  </xsl:function>

  <!-- Space between lines, which is the line height without the height of capital letters. -->
  <xsl:function name="typ:leading" as="map(*)?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="value" select="$style ?line-height" as="item()?"/>
    <xsl:variable name="length" select="if ($value = 'normal') then map{ 'em': 1.2 } else $value ! typ:parse-length(.)"
                  as="map(*)?"/>
    <xsl:variable name="line-height" as="map(*)?"
                  select="$length ! (if (exists(typ:number(.))) then map{ 'em': typ:number(.) } else typ:percent-to-em(.))"/>
    <xsl:sequence select="$line-height ! typ:subtract(., map{ 'em': 0.66 })"/>
  </xsl:function>

  <xsl:variable name="typ:sides" as="map(*)"
                select="map{ 'before': 'top', 'after': 'bottom', 'start': 'left', 'end': 'right' }"/>

  <!-- Merge values of the four sides: a value if all sides have the same, or else a dictionary. -->
  <xsl:function name="typ:merge-sides" as="element()?">
    <xsl:param name="values" as="map(xs:string, element())"/>
    <xsl:variable name="sides" select="('before', 'after', 'start', 'end')[map:contains($values, .)]" as="xs:string*"/>
    <xsl:variable name="first" select="$sides[1] ! $values(.)" as="element()?"/>
    <xsl:choose>
      <xsl:when test="empty($sides)"/>
      <xsl:when test="count($sides) eq 4 and (every $side in $sides satisfies deep-equal($values($side), $first))">
        <xsl:sequence select="$first"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="typ:dictionary($sides ! typ:arg($typ:sides(.), $values(.)))"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:variable name="typ:none" select="typ:literal('none')" as="element(typ:literal)"/>

  <xsl:function name="typ:is-none" as="xs:boolean">
    <xsl:param name="value" as="element()"/>
    <xsl:sequence select="deep-equal($value, $typ:none)"/>
  </xsl:function>

  <!-- Stroke of the borders. The result is none if the style removes them, and empty if it doesn't set them. -->
  <xsl:function name="typ:stroke" as="element()?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="styles" as="xs:string*"
                  select="map:keys($typ:sides) ! $style('border-' || . || '-style')"/>
    <xsl:variable name="strokes" as="map(xs:string, element())">
      <xsl:map>
        <xsl:for-each select="map:keys($typ:sides)">
          <xsl:variable name="line" select="$style('border-' || . || '-style')" as="xs:string?"/>
          <xsl:if test="$line and not($line = ('none', 'hidden'))">
            <xsl:variable name="width" as="element(typ:length)"
                          select="(typ:length($style('border-' || . || '-width')), typ:length('1pt'))[1]"/>
            <xsl:variable name="color" as="element(typ:color)"
                          select="(typ:color($style('border-' || . || '-color')), typ:color('black'))[1]"/>
            <xsl:map-entry key="." select="if ($line = ('dotted', 'dashed'))
                                           then typ:dictionary((typ:arg('paint', $color), typ:arg('thickness', $width),
                                                                typ:arg('dash', typ:string($line))))
                                           else typ:add-values(($width, $color))"/>
          </xsl:if>
        </xsl:for-each>
      </xsl:map>
    </xsl:variable>
    <xsl:sequence select="if (map:size($strokes) gt 0) then typ:merge-sides($strokes)
                          else if (exists($styles)) then $typ:none
                          else ()"/>
  </xsl:function>

  <xsl:function name="typ:padding" as="map(*)?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:param name="side" as="xs:string"/>
    <xsl:sequence select="typ:length-value(($style('padding-' || $side), $style ?padding)[1])"/>
  </xsl:function>

  <xsl:function name="typ:inset" as="element()?">
    <xsl:param name="style" as="map(*)"/>
    <xsl:variable name="paddings" as="map(xs:string, element())">
      <xsl:map>
        <xsl:for-each select="map:keys($typ:sides)">
          <xsl:variable name="padding" select="typ:padding($style, .)" as="map(*)?"/>
          <xsl:if test="exists($padding)">
            <xsl:map-entry key="." select="typ:to-length($padding)"/>
          </xsl:if>
        </xsl:for-each>
      </xsl:map>
    </xsl:variable>
    <xsl:sequence select="typ:merge-sides($paddings)"/>
  </xsl:function>

  <!-- Space before or after a block. XSL-FO measures it from the line, and Typst from the letters. -->
  <xsl:function name="typ:space" as="element()?">
    <xsl:param name="value" as="item()?"/>
    <xsl:sequence select="typ:length-value($value)
                          ! typ:add-values((.[not(typ:is-zero(.))] ! typ:to-length(.), typ:variable('leading')))"/>
  </xsl:function>

  <xsl:function name="typ:spacing-arguments" as="element(typ:arg)*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="typ:arg('above', typ:space($style ?space-before)),
                          typ:arg('below', typ:space($style ?space-after))"/>
  </xsl:function>

  <!-- Arguments of the block function for the background and the borders. -->
  <xsl:function name="typ:box-arguments" as="element(typ:arg)*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      typ:arg('fill', if ($style ?background-color = 'transparent') then $typ:none else typ:color($style ?background-color)),
      typ:arg('stroke', typ:stroke($style)),
      typ:arg('inset', typ:inset($style))
      "/>
  </xsl:function>

  <xsl:function name="typ:block-arguments" as="element(typ:arg)*">
    <xsl:param name="style" as="map(*)"/>
    <xsl:sequence select="
      typ:spacing-arguments($style),
      typ:box-arguments($style),
      $style ?keep-together[. = 'always'] ! typ:arg('breakable', typ:literal(false())),
      $style ?keep-with-next[. = 'always'] ! typ:arg('sticky', typ:literal(true()))
      "/>
  </xsl:function>

</xsl:stylesheet>
