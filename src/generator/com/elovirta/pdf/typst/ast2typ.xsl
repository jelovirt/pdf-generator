<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:ast="com.elovirta.typst.ast"
                xmlns:code="com.elovirta.typst.code"
                xmlns:type="com.elovirta.typst.type"
                xmlns:op="com.elovirta.typst.operator"
                xmlns:foundations="com.elovirta.typst.foundations"
                xmlns:model="com.elovirta.typst.model"
                xmlns:text="com.elovirta.typst.text"
                xmlns:layout="com.elovirta.typst.layout"
                xmlns:visualize="com.elovirta.typst.visualize"
                xmlns:introspection="com.elovirta.typst.introspection"
                xmlns:tpl="com.elovirta.typst.template"
                exclude-result-prefixes="#all"
                expand-text="yes">

  <!--
    Converts an XML syntax tree (AST) of Typst code to Typst code.

    An element that is also in the syntax tree of the com.elovirta.typst plug-in has the same name, namespace, and
    meaning there. That plug-in describes its elements in xsl/ast.xsl. Names are from the Typst reference,
    https://typst.app/docs/reference/. Other elements are an error.

    Code (code):

    - group: Group of statements, with an empty line between groups. The document element is model:document.
    - import, comment, let, set, show, if, return, block: Statements.
    - parameters: Parameters of a function that a let defines. It can be empty.
    - parameter: Parameter @name, with its default value. With @spread, it collects the other arguments.
    - pattern: Variables that a let without @name assigns the items of a collection to.
    - selector: Selector of a show rule.
    - test, then, else: Condition and branches of an if. The condition is an expression.
    - variable: Reference to a variable or to a function, without a call.
    - field: Field @name of the child, such as it.dest. The child can be any expression.
    - function: Function without a name. The parameter elements are before the body.
    - context: Context expression.
    - method: Call of the method @name of the first child, such as figure.where. The other children are the arguments.
    - call: Call of the function that the first child returns. The other children are the arguments.
    - argument: Argument of a call, with @name if the argument has a name. With @spread, the items of the value are
      arguments.

    Values (type):

    - str, int, float, bool, length, ratio, relative, none, auto, label, array.
    - dictionary: The children are pair elements with @key.
    - content: Markup. Text is text, and elements in it are expressions.

    Operators (op). The children are the operands. The operators are in the ast:operators variable, and parentheses are
    added where needed. For more operands, nest the operators. Typst starts from the left, so a + b + c is an add of
    (a + b) and c.

    Function calls. The name of the element is the name of the function, and the children are argument elements.

    - foundations, model, text, layout, visualize, introspection: Functions of the library with the same name in the
      reference.
    - tpl: Functions that base.typ or the generated template defines.

    With @break-items, each argument or item of the element is on its own line. The Typst plug-in has @break on the item
    instead. With @inline, a code block is on one line.
  -->

  <xsl:mode name="typst" on-no-match="fail"/>

  <!-- Statements -->

  <xsl:template match="model:document | code:group" mode="typst">
    <xsl:call-template name="ast:statements"/>
  </xsl:template>

  <xsl:template match="code:import" mode="typst">
    <xsl:text>#import "{@source}": *</xsl:text>
  </xsl:template>

  <xsl:template match="code:comment" mode="typst">
    <xsl:text>// {.}</xsl:text>
  </xsl:template>

  <xsl:template match="code:let" mode="typst">
    <xsl:text>let {@name}</xsl:text>
    <xsl:apply-templates select="code:pattern | code:parameters" mode="#current"/>
    <xsl:text> = </xsl:text>
    <xsl:apply-templates select="* except (code:pattern | code:parameters)" mode="#current"/>
  </xsl:template>

  <!-- Definitions at the top level are in markup, not in code. -->
  <xsl:template match="model:document/code:group/code:let" mode="typst" priority="1">
    <xsl:text>#</xsl:text>
    <xsl:next-match/>
  </xsl:template>

  <xsl:template match="code:parameters | code:pattern" mode="typst">
    <xsl:call-template name="ast:items"/>
  </xsl:template>

  <xsl:template match="code:parameter" mode="typst">
    <xsl:if test="@spread">..</xsl:if>
    <xsl:value-of select="@name"/>
    <xsl:if test="*">
      <xsl:text>: </xsl:text>
      <xsl:apply-templates mode="#current"/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="code:set" mode="typst">
    <xsl:text>set </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:show" mode="typst">
    <xsl:text>show </xsl:text>
    <xsl:apply-templates select="code:selector" mode="#current"/>
    <xsl:text>: </xsl:text>
    <xsl:apply-templates select="* except code:selector" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:selector" mode="typst">
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:if" mode="typst">
    <xsl:text>if </xsl:text>
    <xsl:apply-templates select="code:test/*" mode="#current"/>
    <xsl:text> </xsl:text>
    <xsl:apply-templates select="code:then" mode="#current"/>
    <xsl:if test="code:else">
      <xsl:text> else </xsl:text>
      <xsl:apply-templates select="code:else" mode="#current"/>
    </xsl:if>
  </xsl:template>

  <xsl:template match="code:return" mode="typst">
    <xsl:text>return </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <!-- Another condition: else if. -->
  <xsl:template match="code:else[count(*) eq 1][code:if]" mode="typst" priority="2">
    <xsl:apply-templates select="code:if" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:block | code:then | code:else" mode="typst">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:variable name="inner-indent" select="$indent || '  '" as="xs:string"/>
    <xsl:text>{{&#xA;{$inner-indent}</xsl:text>
    <xsl:call-template name="ast:statements">
      <xsl:with-param name="indent" select="$inner-indent" tunnel="yes"/>
    </xsl:call-template>
    <xsl:text>&#xA;{$indent}}}</xsl:text>
  </xsl:template>

  <xsl:template match="code:block[@inline] | code:if[@inline]/code:then | code:if[@inline]/code:else"
                mode="typst" priority="1">
    <xsl:text>{{ </xsl:text>
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1">; </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
    <xsl:text> }}</xsl:text>
  </xsl:template>

  <!-- Statements on their own lines, with an empty line between groups. -->
  <xsl:template name="ast:statements">
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:for-each select="*">
      <xsl:if test="position() ne 1">
        <xsl:if test="self::code:group">
          <xsl:text>&#xA;</xsl:text>
        </xsl:if>
        <xsl:text>&#xA;{$indent}</xsl:text>
      </xsl:if>
      <xsl:apply-templates select="." mode="#current"/>
    </xsl:for-each>
  </xsl:template>

  <!-- Expressions -->

  <xsl:template match="type:str" mode="typst">
    <xsl:text>"{. => replace('\\', '\\\\') => replace('"', '\\"') => replace('\n', '\\n')}"</xsl:text>
  </xsl:template>

  <xsl:template match="type:int | type:float | type:bool | type:length | type:ratio | type:relative" mode="typst">
    <xsl:value-of select="."/>
  </xsl:template>

  <xsl:template match="type:none | type:auto" mode="typst">
    <xsl:value-of select="local-name()"/>
  </xsl:template>

  <xsl:template match="code:variable[not(contains(@name, '.'))]" mode="typst">
    <xsl:value-of select="@name"/>
  </xsl:template>

  <xsl:template match="code:field" mode="typst">
    <xsl:apply-templates select="*" mode="#current"/>
    <xsl:text>.{@name}</xsl:text>
  </xsl:template>

  <xsl:template match="type:label" mode="typst">
    <xsl:text>&lt;{.}></xsl:text>
  </xsl:template>

  <xsl:template match="type:content" mode="typst">
    <xsl:text>[</xsl:text>
    <xsl:apply-templates mode="#current"/>
    <xsl:text>]</xsl:text>
  </xsl:template>

  <!-- Escape characters that have a meaning in markup. -->
  <xsl:template match="type:content/text()" mode="typst">
    <xsl:value-of select="replace(., '[\[\]\\#*_`$&lt;&gt;@=~\-+/]', '\\$0')"/>
  </xsl:template>

  <xsl:template match="type:content/*" mode="typst" priority="3">
    <xsl:text>#</xsl:text>
    <xsl:next-match/>
  </xsl:template>

  <xsl:template match="type:array | type:dictionary" mode="typst">
    <xsl:call-template name="ast:items"/>
  </xsl:template>

  <!-- An array with one item needs a comma, because parentheses alone only group. -->
  <xsl:template match="type:array[count(*) eq 1][not(@break-items)]" mode="typst">
    <xsl:text>(</xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
    <xsl:text>,)</xsl:text>
  </xsl:template>

  <xsl:template match="type:dictionary[not(*)]" mode="typst">
    <xsl:text>(:)</xsl:text>
  </xsl:template>

  <xsl:template match="type:dictionary/type:pair" mode="typst">
    <xsl:text>{@key}: </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:argument[not(parent::type:dictionary)]" mode="typst">
    <xsl:if test="@spread">..</xsl:if>
    <xsl:text>{@name ! (. || ': ')}</xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:function" mode="typst">
    <xsl:call-template name="ast:items">
      <xsl:with-param name="items" select="code:parameter"/>
    </xsl:call-template>
    <xsl:text> => </xsl:text>
    <xsl:apply-templates select="* except code:parameter" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:function[count(code:parameter) eq 1][code:parameter[not(@spread or *)]]" mode="typst">
    <xsl:text>{code:parameter/@name} => </xsl:text>
    <xsl:apply-templates select="* except code:parameter" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:context" mode="typst">
    <xsl:text>context </xsl:text>
    <xsl:apply-templates select="*" mode="#current"/>
  </xsl:template>

  <xsl:template match="code:method" mode="typst">
    <xsl:apply-templates select="*[1]" mode="#current"/>
    <xsl:text>.{@name}</xsl:text>
    <xsl:call-template name="ast:items">
      <xsl:with-param name="items" select="tail(*)"/>
    </xsl:call-template>
  </xsl:template>

  <xsl:template match="code:call" mode="typst">
    <xsl:apply-templates select="*[1]" mode="#current"/>
    <xsl:call-template name="ast:items">
      <xsl:with-param name="items" select="tail(*)"/>
    </xsl:call-template>
  </xsl:template>

  <!-- Operators -->

  <!--
    All operators of Typst, with their precedence and their number of operands. An operator with a higher precedence
    applies first.
  -->
  <xsl:variable name="ast:operators" as="map(xs:string, map(xs:string, item()))" select="map{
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
    <xsl:variable name="operator" select="$ast:operators(local-name())" as="map(xs:string, item())?"/>
    <xsl:variable name="count" select="count(*)" as="xs:integer"/>
    <xsl:choose>
      <xsl:when test="empty($operator)">
        <xsl:sequence select="error(xs:QName('ast:unknown-operator'), 'Unknown operator ' || name())"/>
      </xsl:when>
      <xsl:when test="$count ne $operator ?operands">
        <xsl:sequence select="error(xs:QName('ast:operand-count'),
                                    name() || ' can''t have ' || $count || ' operands')"/>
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
  <xsl:function name="ast:precedence" as="xs:integer">
    <xsl:param name="expression" as="element()"/>
    <xsl:variable name="number" as="element()?"
                  select="$expression/(self::type:int | self::type:float | self::type:length | self::type:ratio |
                                       self::type:relative)"/>
    <xsl:sequence select="
      if ($expression/self::op:*) then ($ast:operators(local-name($expression)) ?precedence, 8)[1]
      else if ($expression/(self::code:function | self::code:context | self::code:if)) then 0
      else if (matches($number, '\s[+\-]\s')) then $ast:operators ?add ?precedence
      else if (starts-with($number, '-')) then $ast:operators ?negate ?precedence
      else 8"/>
  </xsl:function>

  <!-- Parentheses for expressions that would otherwise be split. -->
  <xsl:template match="op:*/*[ast:precedence(.) lt ast:precedence(..)] |
                       op:*/*[ast:precedence(.) eq ast:precedence(..)][preceding-sibling::* or count(../*) eq 1] |
                       (code:method | code:field)/*[1][ast:precedence(.) lt 8] |
                       code:call/*[1][not(self::code:variable)] |
                       type:content/*[not(self::code:context or self::code:if)][ast:precedence(.) lt 8]"
                mode="typst" priority="2">
    <xsl:text>(</xsl:text>
    <xsl:next-match/>
    <xsl:text>)</xsl:text>
  </xsl:template>

  <!-- Calls -->

  <xsl:template match="(foundations:* | model:* | text:* | layout:* | visualize:* | introspection:* | tpl:*)
                       [empty(* except code:argument)]"
                mode="typst">
    <xsl:value-of select="local-name()"/>
    <xsl:call-template name="ast:items"/>
  </xsl:template>

  <!-- The title page has a parameter with the same name as the function. -->
  <xsl:template match="model:title" mode="typst" priority="1">
    <xsl:text>std.</xsl:text>
    <xsl:next-match/>
  </xsl:template>

  <!-- Arguments or items in parentheses. -->
  <xsl:template name="ast:items">
    <xsl:param name="items" select="*" as="element()*"/>
    <xsl:param name="indent" select="''" as="xs:string" tunnel="yes"/>
    <xsl:variable name="inner-indent" select="$indent || '  '" as="xs:string"/>
    <xsl:text>(</xsl:text>
    <xsl:choose>
      <xsl:when test="@break-items">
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
