<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:t="http://com.elovirta.pdf/typst"
                xmlns:op="http://com.elovirta.pdf/typst/operator"
                xmlns:std="http://com.elovirta.pdf/typst/std"
                xmlns:tpl="http://com.elovirta.pdf/typst/template"
                exclude-result-prefixes="xs t op std tpl"
                expand-text="yes">

  <!--
    Converts an XML syntax tree of Typst code to Typst code.

    Syntax, in the namespace http://com.elovirta.pdf/typst (t). Other elements in this namespace are an error.

    - document, group: Groups of statements, with an empty line between groups.
    - import, comment, let, set, show, if, return, code-block: Statements.
    - params, param: Parameters of a let or a function. With @spread, a parameter collects the other arguments.
    - pattern: Variables that a let without @name assigns the items of a collection to.
    - selector: Selector of a show rule.
    - test, then, else: Condition and branches of an if. The condition is an expression.
    - string, length, color: Values.
    - literal: none, auto, a boolean, or a number.
    - content: Markup. Elements in it are expressions.
    - variable: Reference to a variable or to a function, without a call.
    - field: Field @name of the child, such as it.dest. The child can be any expression.
    - array, dictionary: Collections. The children of a dictionary are entry elements.
    - entry: Value of the key @key in a dictionary.
    - function, context: Function without a name, and context expression.
    - method: Call of the method @name of the first child. The other children are the arguments.
    - call: Call of the function that the first child returns. The other children are the arguments.
    - arg: Named argument of a call.
    - spread: Collection whose items are arguments of a call.
    - label: Label, such as <dita:note>.

    Operators, in the namespace http://com.elovirta.pdf/typst/operator (op). The children are the operands. The
    operators are in the t:operators variable, and parentheses are added where needed.

    - One operand: negate, plus, not.
    - Two operands: add, subtract, multiply, divide, eq, ne, lt, le, gt, ge, in, not-in, and, or, assign, add-assign,
      subtract-assign, multiply-assign, divide-assign.

    For more operands, nest the operators. Typst starts from the left, so a + b + c is an add of (a + b) and c.

    Function calls. The name of the element is the name of the function, and the children are the arguments. With
    @method, it is a call of a method of the function, such as "with".

    - http://com.elovirta.pdf/typst/std (std): Functions of the Typst standard library.
    - http://com.elovirta.pdf/typst/template (tpl): Functions that base.typ or the generated template defines.

    With @break, each argument or item is on its own line. With @inline, a code block is on one line.
  -->

  <xsl:mode name="typst" on-no-match="fail"/>

  <!-- Statements -->

  <xsl:template match="t:document | t:group" mode="typst">
    <xsl:call-template name="t:statements"/>
  </xsl:template>

  <xsl:template match="t:import" mode="typst">
    <xsl:text>#import "{@src}": *</xsl:text>
  </xsl:template>

  <xsl:template match="t:comment" mode="typst">
    <xsl:text>// {.}</xsl:text>
  </xsl:template>

  <xsl:template match="t:let" mode="typst">
    <xsl:text>let {@name}</xsl:text>
    <xsl:apply-templates select="t:pattern | t:params" mode="#current"/>
    <xsl:text> = </xsl:text>
    <xsl:apply-templates select="* except (t:pattern | t:params)" mode="#current"/>
  </xsl:template>

  <!-- Definitions at the top level are in markup, not in code. -->
  <xsl:template match="t:document/t:group/t:let" mode="typst" priority="1">
    <xsl:text>#</xsl:text>
    <xsl:next-match/>
  </xsl:template>

  <xsl:template match="t:params | t:pattern" mode="typst">
    <xsl:call-template name="t:list"/>
  </xsl:template>

  <xsl:template match="t:param" mode="typst">
    <xsl:if test="@spread">..</xsl:if>
    <xsl:value-of select="@name"/>
    <xsl:if test="*">
      <xsl:text>: </xsl:text>
      <xsl:apply-templates mode="#current"/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="t:set" mode="typst">
    <xsl:text>set </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:show" mode="typst">
    <xsl:text>show </xsl:text>
    <xsl:apply-templates select="t:selector" mode="#current"/>
    <xsl:text>: </xsl:text>
    <xsl:apply-templates select="* except t:selector" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:selector" mode="typst">
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:if" mode="typst">
    <xsl:text>if </xsl:text>
    <xsl:apply-templates select="t:test/*" mode="#current"/>
    <xsl:text> </xsl:text>
    <xsl:apply-templates select="t:then" mode="#current"/>
    <xsl:if test="t:else">
      <xsl:text> else </xsl:text>
      <xsl:apply-templates select="t:else" mode="#current"/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="t:return" mode="typst">
    <xsl:text>return </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <!-- Another condition: else if. -->
  <xsl:template match="t:else[count(*) eq 1][t:if]" mode="typst" priority="2">
    <xsl:apply-templates select="t:if" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:code-block | t:then | t:else" mode="typst">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:variable name="inner-indent" select="$indent || '  '" as="xs:string"/>
    <xsl:text>{{&#xA;{$inner-indent}</xsl:text>
    <xsl:call-template name="t:statements">
      <xsl:with-param name="indent" select="$inner-indent" tunnel="yes"/>
    </xsl:call-template>
    <xsl:text>&#xA;{$indent}}}</xsl:text>
  </xsl:template>

  <xsl:template match="t:code-block[@inline] | t:if[@inline]/t:then | t:if[@inline]/t:else" mode="typst" priority="1">
    <xsl:text>{{ </xsl:text>
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1">; </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
    <xsl:text> }}</xsl:text>
  </xsl:template>

  <!-- Statements on their own lines, with an empty line between groups. -->
  <xsl:template name="t:statements">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1">
        <xsl:if test="self::t:group">
          <xsl:text>&#xA;</xsl:text>
        </xsl:if>
        <xsl:text>&#xA;{$indent}</xsl:text>
      </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
  </xsl:template>

  <!-- Expressions -->

  <xsl:template match="t:string" mode="typst">
    <xsl:text>"{. => replace('\\', '\\\\') => replace('"', '\\"') => replace('\n', '\\n')}"</xsl:text>
  </xsl:template>

  <xsl:template match="t:length | t:literal | t:color" mode="typst">
    <xsl:value-of select="."/>
  </xsl:template>

  <xsl:template match="t:color[starts-with(., '#')]" mode="typst">
    <xsl:text>rgb("{.}")</xsl:text>
  </xsl:template>

  <xsl:template match="t:variable[not(contains(@name, '.'))]" mode="typst">
    <xsl:value-of select="@name"/>
  </xsl:template>

  <xsl:template match="t:field" mode="typst">
    <xsl:apply-templates select="*" mode="#current"/>
    <xsl:text>.{@name}</xsl:text>
  </xsl:template>

  <xsl:template match="t:label" mode="typst">
    <xsl:text>&lt;{@name}></xsl:text>
  </xsl:template>

  <xsl:template match="t:content" mode="typst">
    <xsl:text>[</xsl:text>
    <xsl:apply-templates mode="#current"/>
    <xsl:text>]</xsl:text>
  </xsl:template>

  <xsl:template match="t:content/text()" mode="typst">
    <xsl:value-of select="."/>
  </xsl:template>

  <xsl:template match="t:content/*" mode="typst" priority="3">
    <xsl:text>#</xsl:text>
    <xsl:next-match/>
  </xsl:template>

  <xsl:template match="t:array | t:dictionary" mode="typst">
    <xsl:call-template name="t:list"/>
  </xsl:template>

  <!-- An array with one item needs a comma, because parentheses alone only group. -->
  <xsl:template match="t:array[count(*) eq 1][not(@break)]" mode="typst">
    <xsl:text>(</xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
    <xsl:text>,)</xsl:text>
  </xsl:template>

  <xsl:template match="t:dictionary[not(*)]" mode="typst">
    <xsl:text>(:)</xsl:text>
  </xsl:template>

  <xsl:template match="t:dictionary/t:entry" mode="typst">
    <xsl:text>{@key}: </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:arg[not(parent::t:dictionary)]" mode="typst">
    <xsl:text>{@name}: </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:spread" mode="typst">
    <xsl:text>..</xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:function" mode="typst">
    <xsl:apply-templates select="t:params" mode="#current"/>
    <xsl:text> => </xsl:text>
    <xsl:apply-templates select="* except t:params" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:function/t:params[count(*) eq 1][t:param[not(@spread or *)]]" mode="typst">
    <xsl:apply-templates select="t:param" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:context" mode="typst">
    <xsl:text>context </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="t:method" mode="typst">
    <xsl:apply-templates select="*[1]" mode="#current"/>
    <xsl:text>.{@name}</xsl:text>
    <xsl:call-template name="t:list">
      <xsl:with-param name="items" select="tail(*)"/>
    </xsl:call-template>
  </xsl:template>

  <xsl:template match="t:call" mode="typst">
    <xsl:apply-templates select="*[1]" mode="#current"/>
    <xsl:call-template name="t:list">
      <xsl:with-param name="items" select="tail(*)"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Operators -->

  <!--
    All operators of Typst, with their precedence and their number of operands. An operator with a higher precedence
    applies first.
  -->
  <xsl:variable name="t:operators" as="map(xs:string, map(xs:string, item()))" select="map{
    'negate':          map{ 'symbol': '-',      'precedence': 7, 'operands': 1 },
    'plus':            map{ 'symbol': '+',      'precedence': 7, 'operands': 1 },
    'multiply':        map{ 'symbol': '*',      'precedence': 6, 'operands': 2 },
    'divide':          map{ 'symbol': '/',      'precedence': 6, 'operands': 2 },
    'add':             map{ 'symbol': '+',      'precedence': 5, 'operands': 2 },
    'subtract':        map{ 'symbol': '-',      'precedence': 5, 'operands': 2 },
    'eq':              map{ 'symbol': '==',     'precedence': 4, 'operands': 2 },
    'ne':              map{ 'symbol': '!=',     'precedence': 4, 'operands': 2 },
    'lt':              map{ 'symbol': '&lt;',      'precedence': 4, 'operands': 2 },
    'le':              map{ 'symbol': '&lt;=',     'precedence': 4, 'operands': 2 },
    'gt':              map{ 'symbol': '>',      'precedence': 4, 'operands': 2 },
    'ge':              map{ 'symbol': '>=',     'precedence': 4, 'operands': 2 },
    'in':              map{ 'symbol': 'in',     'precedence': 4, 'operands': 2 },
    'not-in':          map{ 'symbol': 'not in', 'precedence': 4, 'operands': 2 },
    'not':             map{ 'symbol': 'not ',   'precedence': 3, 'operands': 1 },
    'and':             map{ 'symbol': 'and',    'precedence': 3, 'operands': 2 },
    'or':              map{ 'symbol': 'or',     'precedence': 2, 'operands': 2 },
    'assign':          map{ 'symbol': '=',      'precedence': 1, 'operands': 2 },
    'add-assign':      map{ 'symbol': '+=',     'precedence': 1, 'operands': 2 },
    'subtract-assign': map{ 'symbol': '-=',     'precedence': 1, 'operands': 2 },
    'multiply-assign': map{ 'symbol': '*=',     'precedence': 1, 'operands': 2 },
    'divide-assign':   map{ 'symbol': '/=',     'precedence': 1, 'operands': 2 }
  }"/>

  <xsl:template match="op:*" mode="typst">
    <xsl:variable name="operator" select="$t:operators(local-name())" as="map(xs:string, item())?"/>
    <xsl:variable name="count" select="count(*)" as="xs:integer"/>
    <xsl:choose>
      <xsl:when test="empty($operator)">
        <xsl:sequence select="error(xs:QName('t:unknown-operator'), 'Unknown operator ' || name())"/>
      </xsl:when>
      <xsl:when test="$count ne $operator ?operands">
        <xsl:sequence select="error(xs:QName('t:operand-count'), name() || ' can''t have ' || $count || ' operands')"/>
      </xsl:when>
      <xsl:when test="$count eq 1">
        <xsl:text>{$operator ?symbol}</xsl:text>
        <xsl:apply-templates select="*" mode="#current"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:apply-templates select="*[1]" mode="#current"/>
        <xsl:text> {$operator ?symbol} </xsl:text>
        <xsl:apply-templates select="*[2]" mode="#current"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!--
    Precedence of an expression, from 0 to 8. A length can be a sum, such as "1em + 2pt", and a number or a length can
    be negative. A function, a context, or an if extends as far as possible, and other expressions are never split.
  -->
  <xsl:function name="t:precedence" as="xs:integer">
    <xsl:param name="expression" as="element()"/>
    <xsl:sequence select="
      if ($expression/self::op:*) then ($t:operators(local-name($expression)) ?precedence, 8)[1]
      else if ($expression/(self::t:function | self::t:context | self::t:if)) then 0
      else if ($expression/self::t:length[matches(., '\s[+\-]\s')]) then $t:operators ?add ?precedence
      else if ($expression/(self::t:length | self::t:literal)[starts-with(., '-')]) then $t:operators ?negate ?precedence
      else 8"/>
  </xsl:function>

  <!-- Parentheses for expressions that would otherwise be split. -->
  <xsl:template match="op:*/*[t:precedence(.) lt t:precedence(..)] |
                       op:*/*[t:precedence(.) eq t:precedence(..)][preceding-sibling::* or count(../*) eq 1] |
                       (t:method | t:field)/*[1][t:precedence(.) lt 8] |
                       t:call/*[1][not(self::t:variable)] |
                       t:content/*[self::op:* or self::t:function or self::t:length or self::t:literal]
                                  [t:precedence(.) lt 8]"
                mode="typst" priority="2">
    <xsl:text>(</xsl:text>
    <xsl:next-match/>
    <xsl:text>)</xsl:text>
  </xsl:template>

  <!-- Calls -->

  <xsl:template match="std:* | tpl:*" mode="typst">
    <xsl:apply-templates select="." mode="function-name"/>
    <xsl:if test="@method">.{@method}</xsl:if>
    <xsl:call-template name="t:list"/>
  </xsl:template>

  <xsl:template match="std:* | tpl:*" mode="function-name">
    <xsl:value-of select="local-name()"/>
  </xsl:template>

  <!-- Elements that have a shorter name than their function, as in the document model of com.elovirta.typst. -->

  <xsl:template match="std:caption" mode="function-name">figure.caption</xsl:template>

  <xsl:template match="std:cell" mode="function-name">table.cell</xsl:template>

  <!-- The title page has a parameter with the same name. -->
  <xsl:template match="std:title" mode="function-name">std.title</xsl:template>

  <!-- Arguments or items in parentheses. -->
  <xsl:template name="t:list">
    <xsl:param name="items" select="*" as="element()*"/>
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:variable name="inner-indent" select="$indent || '  '" as="xs:string"/>
    <xsl:text>(</xsl:text>
    <xsl:choose>
      <xsl:when test="@break">
        <xsl:for-each select="$items">
          <xsl:text>&#xA;{$inner-indent}</xsl:text>
          <xsl:apply-templates select="." mode="#current">
            <xsl:with-param name="indent" select="$inner-indent" tunnel="yes"/>
          </xsl:apply-templates>
          <xsl:text>,</xsl:text>
        </xsl:for-each>
        <xsl:text>&#xA;{$indent}</xsl:text>
      </xsl:when>
      <xsl:otherwise>
        <xsl:for-each select="$items">
          <xsl:if test="position() ne 1">, </xsl:if>
          <xsl:apply-templates select="." mode="#current"/>
        </xsl:for-each>
      </xsl:otherwise>
    </xsl:choose>
    <xsl:text>)</xsl:text>
  </xsl:template>

</xsl:stylesheet>
